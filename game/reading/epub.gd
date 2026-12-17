extends RefCounted
## Data only. No extraction, script evaluation, resource loading or external URLs.
## Each worker owns its ZIPReader and parsers. No nodes or UI on this thread.
const MAX_BOOK:=96*1024*1024
const MAX_ENTRY:=4*1024*1024
const MAX_TEXT:=20*1024*1024
const MAX_CHAPTERS:=1500
const BAD:="This file is not a readable EPUB."
const LARGE:="This book exceeds the reader’s size limits."
const LOCKED:="This edition contains protected text. Choose a DRM-free EPUB."
const FIXED:="Fixed-layout books are not supported."
const SKIP:=["head","script","style","svg","audio","video","canvas","iframe","object","form","nav","noscript"]
const BLOCK:=["p","div","blockquote","aside","section","li","tr","article","header","footer","pre","br","hr"]
const HEAD:=["h1","h2","h3","h4","h5","h6"]
var zip:=ZIPReader.new()
var lengths:={}
var total:=0
var issue:=""
var words:=RegEx.new()
var blocks_left:=90000

func _init() -> void:
    words.compile("[\\t\\n\\r ]+")

# ZIPReader allocates an entry's declared size. Bound the directory before
# opening it and check every requested size before reading any content.
func directory(path:String) -> bool:
    var f:=FileAccess.open(path,FileAccess.READ)
    if not f:return false
    var size:=f.get_length()
    if size<22 or size>MAX_BOOK:
        if size>MAX_BOOK:issue=LARGE
        return false
    var tail_size:=mini(size,65557)
    f.seek(size-tail_size)
    var tail:=f.get_buffer(tail_size)
    for i in range(tail.size()-22,-1,-1):
        if tail[i]!=80 or tail.decode_u32(i)!=0x06054b50:continue
        if i+22+tail.decode_u16(i+20)!=tail.size():continue
        var count:=tail.decode_u16(i+10)
        var bytes:=tail.decode_u32(i+12)
        var offset:=tail.decode_u32(i+16)
        if count>6000 or bytes>3*1024*1024:
            issue=LARGE
            return false
        if tail.decode_u32(i+4)!=0 or tail.decode_u16(i+8)!=count:return false
        if offset+bytes!=size-tail_size+i:return false
        f.seek(offset)
        var entries:=f.get_buffer(bytes)
        var at:=0
        for n in count:
            if at+46>entries.size() or entries.decode_u32(at)!=0x02014b50:return false
            var length:=entries.decode_u16(at+28)
            var end:=at+46+length+entries.decode_u16(at+30)+entries.decode_u16(at+32)
            if length==0 or length>1024 or end>entries.size():return false
            var key:=entries.slice(at+46,at+46+length).get_string_from_utf8()
            if key.to_utf8_buffer().size()!=length or key.begins_with("/") or "\\" in key or ":" in key or ".." in key.split("/") or lengths.has(key):return false
            if entries.decode_u16(at+8)&1:
                issue=LOCKED
                return false
            if entries.decode_u32(at+42)>=offset:return false
            lengths[key]=entries.decode_u32(at+24)
            at=end
        return at==bytes
    return false

func xml(path:String) -> XMLParser:
    var length:int=lengths.get(path,0)
    if length<=0:return null
    total+=length
    if length>MAX_ENTRY or total>MAX_TEXT:
        issue=LARGE
        return null
    var raw:=zip.read_file(path,true)
    if raw.size()!=length or raw.find(0)>=0:return null
    if "<!ENTITY" in raw.get_string_from_utf8():return null
    var parser:=XMLParser.new()
    if parser.open_buffer(raw)!=OK:return null
    return parser

func local_name(parser:XMLParser) -> String:
    return parser.get_node_name().get_file().rsplit(":",true,1)[-1].to_lower()

func resolve(base:String,href:String) -> String:
    var value:=href.get_slice("#",0).uri_decode()
    if value.is_empty() or value.begins_with("/") or ":" in value or "\\" in value:return ""
    var parts:=base.get_base_dir().split("/",false)
    for part in value.split("/",false):
        if part==".":continue
        if part=="..":
            if parts.is_empty():return ""
            parts.remove_at(parts.size()-1)
        else:parts.append(part)
    return "/".join(parts)

func package_path() -> String:
    var doc:=xml("META-INF/container.xml")
    if not doc:return ""
    while doc.read()==OK:
        if doc.get_node_type()==XMLParser.NODE_ELEMENT and local_name(doc)=="rootfile":
            return resolve("",doc.get_named_attribute_value_safe("full-path"))
    return ""

func package(path:String,book:Dictionary) -> Array:
    var doc:=xml(path)
    if not doc:return []
    var items:={}
    var order:=[]
    var field:=""
    var title:=""
    var author:=""
    while doc.read()==OK:
        match doc.get_node_type():
            XMLParser.NODE_ELEMENT:
                var tag:=local_name(doc)
                if tag=="item":
                    var kind:=doc.get_named_attribute_value_safe("media-type")
                    var props:=doc.get_named_attribute_value_safe("properties")
                    if kind in ["application/xhtml+xml","text/html"] and not "nav" in props.split(" "):
                        items[doc.get_named_attribute_value_safe("id")]=resolve(path,doc.get_named_attribute_value_safe("href"))
                elif tag=="itemref":
                    if doc.get_named_attribute_value_safe("linear")!="no":
                        order.append(doc.get_named_attribute_value_safe("idref"))
                    if order.size()>MAX_CHAPTERS:
                        issue=LARGE
                        return []
                elif tag=="meta":
                    if doc.get_named_attribute_value_safe("property")=="rendition:layout":field="layout"
                    elif doc.get_named_attribute_value_safe("name")=="fixed-layout" and doc.get_named_attribute_value_safe("content")=="true":
                        issue=FIXED
                        return []
                elif tag=="language" and not book.has("language"):field="language"
                elif tag=="title" and title=="":field="title"
                elif tag=="creator" and author=="":field="author"
                if doc.is_empty():field=""
            XMLParser.NODE_ELEMENT_END:field=""
            XMLParser.NODE_TEXT:
                if field=="" :continue
                var text:=clean(doc.get_node_data()).strip_edges().left(240)
                if field=="language":book.language=text.to_lower()
                elif field=="title":title=text
                elif field=="author":author=text
                elif field=="layout" and text=="pre-paginated":
                    issue=FIXED
                    return []
    if not title.is_empty():book.title=title
    book.author=author
    var paths:=[]
    for id in order:
        if items.has(id):
            var file:String=items[id]
            if not lengths.has(file):return []
            paths.append(file)
    return paths

func clean(text:String) -> String:
    if "&" in text:
        text=text.replace("&nbsp;"," ").replace("&amp;","&").replace("&mdash;","—").replace("&ndash;","–")
        text=text.replace("&ldquo;","“").replace("&rdquo;","”").replace("&rsquo;","’").replace("&hellip;","…")
    return words.sub(text.replace("\u00a0"," ").replace("\u00ad","")," ",true)

func append_block(section:Dictionary,text:String,heading:bool,emphasis:Array) -> void:
    var content:=text.strip_edges()
    if content.is_empty():return
    if content.length()>64000 or blocks_left<=0:
        issue=LARGE
        return
    blocks_left-=1
    if heading and section.title=="":section.title=content.left(180)
    var trim:=text.length()-text.lstrip(" ").length()
    var marks:=PackedInt32Array()
    for edge in emphasis:marks.append(clampi(edge-trim,0,content.length()))
    # Some novels put every chapter in one XHTML file. Bound the typesetter's
    # working set without inventing entries in the table of contents.
    if section.length-section.chunk_start>=20000 or section.blocks.size()-section.chunks[-1]>=240:
        section.chunks.append(section.blocks.size())
        section.chunk_start=section.length
    section.blocks.append({"text":content,"heading":heading,"marks":marks,"start":section.length})
    section.length+=content.length()+1

func chapter(path:String) -> Dictionary:
    var doc:=xml(path)
    if not doc:return {}
    var part:={"blocks":[],"title":"","length":0,"chunks":[0],"chunk_start":0}
    var body:=false
    var skip:=0
    var heading:=false
    var italic:=0
    var text:=""
    var marks:=[]
    var stack:=PackedStringArray()
    while doc.read()==OK and issue=="":
        var type:=doc.get_node_type()
        if type==XMLParser.NODE_TEXT or type==XMLParser.NODE_CDATA:
            if body and skip==0:
                var line:=clean(doc.get_node_data() if type==XMLParser.NODE_TEXT else doc.get_node_name())
                if text.is_empty() or text.ends_with(" "):line=line.lstrip(" ")
                text+=line
                if text.length()>64000:issue=LARGE
            continue
        if type!=XMLParser.NODE_ELEMENT and type!=XMLParser.NODE_ELEMENT_END:continue
        var tag:=local_name(doc)
        var start:=type==XMLParser.NODE_ELEMENT
        var empty:=start and doc.is_empty()
        if not empty:
            if start:
                if stack.size()>=96:return {}
                stack.append(tag)
            else:
                if stack.is_empty() or stack[-1]!=tag:return {}
                stack.remove_at(stack.size()-1)
        if skip>0:
            if not empty:skip+=1 if start else -1
            continue
        if start and (tag in SKIP or doc.get_named_attribute_value_safe("aria-hidden")=="true"):
            if not empty:skip=1
            continue
        if tag=="body" and start:body=true
        if not body:continue
        if tag in BLOCK or tag in HEAD or tag=="body":
            if italic>0:marks.append(text.length())
            append_block(part,text,heading,marks)
            text=""
            marks=[0] if italic>0 else []
            if tag in HEAD:heading=start
            if tag=="body" and not start:body=false
        elif tag in ["em","i","cite"] and not empty:
            if start:
                if italic==0:marks.append(text.length())
                italic+=1
            else:
                italic-=1
                if italic==0:marks.append(text.length())
    if body or not stack.is_empty() or issue!="":return {}
    return part

func read_book(path:String,full:bool) -> Dictionary:
    var book:={"path":path,"id":"","title":path.get_file().get_basename(),"author":"","error":BAD}
    if not directory(path):
        if issue!="":book.error=issue
        return book
    if zip.open(path)!=OK:return book
    var files:=package(package_path(),book)
    if not files.is_empty() and lengths.has("META-INF/encryption.xml"):
        var enc:=xml("META-INF/encryption.xml")
        if not enc:issue=LOCKED
        else:
            while enc.read()==OK:
                if enc.get_node_type()==XMLParser.NODE_ELEMENT and local_name(enc)=="cipherreference":
                    if resolve("",enc.get_named_attribute_value_safe("URI")) in files:issue=LOCKED
    if issue=="" and not files.is_empty():
        book.id=FileAccess.get_sha256(path)
        if book.id!="":book.error=""
        if full:
            book.sections=[]
            book.length=0
            for file in files:
                var part:=chapter(file)
                if part.is_empty():
                    book.error="A chapter is missing or unreadable."
                    break
                if part.blocks.is_empty():continue
                if part.title=="":part.title="Section %d"%(book.sections.size()+1)
                part.start=book.length
                book.length+=part.length
                book.sections.append(part)
            if book.sections.is_empty():book.error="No readable chapters in this edition."
    if issue!="":book.error=issue
    zip.close()
    return book
