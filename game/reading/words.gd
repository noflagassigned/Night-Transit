extends Control
## Screen coordinates are derived from the same shaped paragraphs used by Layout.draw.
const Lexicon=preload("res://reading/lexicon.gd")
const GOLD=Color("dbac70")
const PAPER=Color("e3d3b4")
const SAGE=Color("8cafa6")
const LANG=["","English","Español","中文 → English"]
@onready var reader=get_parent()
var lex:=Lexicon.new()
var cursor:=Vector2.ZERO
var pad:=false
var lifetime:=0.
var selected:={}
var card:={}
var notebook:=false
var saved:Array=[]
var position_in_list:=0
var scroll:=0
var last_scroll:=0
var panel:=Rect2()
var targets:=[]
var face:Font
var title_face:Font
var lines:=TextParagraph.new()
var candidates:=[]
var choice:=0
var letter:=RegEx.create_from_string("^[\\p{L}\\p{M}]+$")
var stick:=Vector2.ZERO
var pad_device:=-1

func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter=Control.MOUSE_FILTER_IGNORE

func reset() -> void:
    selected={}
    candidates=[]
    card={}
    notebook=false
    lifetime=0.
    pad=false
    targets.clear()
    lines.clear()
    queue_redraw()

func modal() -> bool:return notebook or not card.is_empty()

func load_notes() -> void:
    reset()
    saved=[]
    var path:String=reader.save_path+".words"
    if not FileAccess.file_exists(path):return
    var data=JSON.parse_string(FileAccess.get_file_as_string(path))
    if data is Array:
        for item in data:
            if item is Dictionary and item.has_all(["word","body","title","id","chapter","section","offset","context","lang","date"]) and item.word is String and item.body is String and int(item.lang) in [1,2,3]:
                saved.append(item)

func note_id() -> int:
    for i in saved.size():
        if saved[i].has("parallel") or card.has("parallel"):
            if card.has("parallel") and saved[i].get("parallel")==card.parallel:return i
            continue
        if saved[i].word.to_lower()==card.word.to_lower() and int(saved[i].lang)==int(card.lang):return i
    return -1

func toggle() -> void:
    var next:=saved.duplicate()
    var i:=note_id()
    if i<0:next.push_front(card)
    else:next.remove_at(i)
    var path:String=reader.save_path+".words"
    var f:=FileAccess.open(path+".tmp",FileAccess.WRITE)
    if f:
        f.store_string(JSON.stringify(next))
        f.flush()
        var ok:=f.get_error()==OK
        f.close()
        if ok and DirAccess.rename_absolute(ProjectSettings.globalize_path(path+".tmp"),ProjectSettings.globalize_path(path))==OK:
            saved=next
            position_in_list=clampi(position_in_list,0,maxi(0,saved.size()-1))
            if notebook:card={}
            queue_redraw()
            return
    reader.message("Could not save vocabulary.")

func language() -> int:
    if reader.prefs.dictionary:return reader.prefs.dictionary
    var code:String=reader.book.get("language","")
    if code.begins_with("zh") or code in ["cmn","zho","chi"]:return 3
    if code.begins_with("es") or code=="spa":return 2
    return 1

func tick(dt:float) -> void:
    if reader.mode!="page" or modal() or language()==4:return
    if pad_device>=0 and pad_device in Input.get_connected_joypads():
        stick=Vector2(Input.get_joy_axis(pad_device,JOY_AXIS_LEFT_X),Input.get_joy_axis(pad_device,JOY_AXIS_LEFT_Y))
        if stick.length()>.22:move_cursor(stick,dt)
    if lifetime>0.:
        lifetime-=dt
        if lifetime<=0.:reset()

func move_cursor(axis:Vector2,dt:float) -> void:
    var leaf:Rect2=reader.layout.sheet
    if not pad:cursor=leaf.get_center()
    var edge:=Vector2(reader.layout.inset+1.,74.)
    cursor=(cursor+axis.normalized()*pow(axis.length(),1.7)*minf(.05,dt)*550.).clamp(leaf.position+edge,leaf.end-edge)
    hover(cursor,true)

func hover(at:Vector2,controller:=false) -> void:
    if modal() or reader.mode!="page" or language()==4:return
    pad=controller
    lifetime=5.
    selected={}
    candidates=[]
    choice=0
    queue_redraw()
    var layout=reader.layout
    var pos:Vector2=at-layout.sheet.position-Vector2(layout.inset,0)
    if reader.page>=layout.pages.size() or pos.x<0 or pos.x>layout.body_width:return
    var ts:=TextServerManager.get_primary_interface()
    var nearest:=1e6
    var line:Dictionary={}
    for row in layout.pages[reader.page]:
        var height:float=row.p.get_line_ascent(row.n)+row.p.get_line_descent(row.n)
        var gap:=absf(pos.y-row.y-height*.5)
        if gap<nearest and gap<=height*.55+(12. if pad else 0.):
            nearest=gap
            line=row
    if line.is_empty():return
    var rid:RID=line.p.get_line_rid(line.n)
    var span:Vector2i=line.p.get_line_range(line.n)
    var text:String=line.block.text
    var width:float=line.p.get_line_width(line.n)
    if pos.x>width+(100. if pad else 0.):return
    var hit:=ts.shaped_text_hit_test_position(rid,pos.x)
    var index:=-1
    nearest=100. if pad else .01
    for i in range(maxi(span.x,hit-10),mini(span.y,hit+10)):
        if not letter.search(text[i]):continue
        for rect in ts.shaped_text_get_selection(rid,i,i+1):
            var gap:=maxf(0.,maxf(rect.x-pos.x,pos.x-rect.y))
            if gap<nearest:
                nearest=gap
                index=i
    if index<0:return
    var lang:=language()
    if Lexicon.chinese(text[index]):
        if not reader.prefs.dictionary:lang=3
        lex.use(lang)
        for length in range(6,1,-1):
            for a in range(maxi(0,index-length+1),mini(index+1,text.length()-length+1)):
                var key:=text.substr(a,length)
                if lex.entry(key):candidates.append(Vector2i(a,a+length))
        candidates.append(Vector2i(index,index+1))
    else:
        var a:=index
        var b:=index+1
        while a>0 and index-a<100 and belongs(text,a-1):a-=1
        while b<text.length() and b-index<100 and belongs(text,b):b+=1
        candidates.append(Vector2i(a,b))
    selected={"line":line,"lang":lang}
    select_range()

func belongs(text:String,i:int) -> bool:
    if Lexicon.chinese(text[i]):return false
    if text[i] in ["'","’","-"]:return i>0 and i+1<text.length() and letter.search(text[i-1])!=null and letter.search(text[i+1])!=null
    return letter.search(text[i])!=null

func select_range() -> void:
    var span:Vector2i=candidates[choice]
    var row:Dictionary=selected.line
    selected.word=row.block.text.substr(span.x,span.y-span.x)
    selected.offset=row.block.start+span.x
    selected.rects=[]
    var ts:=TextServerManager.get_primary_interface()
    for other in reader.layout.pages[reader.page]:
        if other.p!=row.p:continue
        var bounds:Vector2i=other.p.get_line_range(other.n)
        if bounds.x>=span.y or bounds.y<=span.x:continue
        var rid:RID=other.p.get_line_rid(other.n)
        var y:float=other.y+other.p.get_line_ascent(other.n)+other.p.get_line_descent(other.n)
        for r in ts.shaped_text_get_selection(rid,maxi(span.x,bounds.x),mini(span.y,bounds.y)):
            var start:=Vector2(reader.layout.inset+r.x,y)+Vector2(reader.layout.sheet.position)
            selected.rects.append(Rect2(start,Vector2(r.y-r.x,2.)))

func define() -> void:
    reader.narrator.pause(true)
    if selected.is_empty():return
    lex.use(selected.lang)
    var body:=lex.meaning(selected.word)
    var text:String=selected.line.block.text
    var span:Vector2i=candidates[choice]
    var a:=span.x
    var b:=span.y
    while a>0 and span.x-a<140 and text[a-1] not in ".?!。！？":a-=1
    while b<text.length() and b-span.y<140:
        b+=1
        if text[b-1] in ".?!。！？":break
    card={"word":selected.word,"lang":selected.lang,"body":body,"context":text.substr(a,b-a).strip_edges(),
        "title":reader.book.title,"section":reader.book.sections[reader.chapter].title,"chapter":reader.chapter,
        "offset":selected.offset,"id":reader.book.id,"date":Time.get_date_string_from_system()}
    pad=false
    prepare()

func prepare() -> void:
    if not face:
        face=Lexicon.font(ThemeDB.fallback_font)
        title_face=Lexicon.font(reader.Layout.SERIF)
    scroll=0
    lines.clear()
    lines.width=414.
    lines.break_flags=TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE
    if card:
        var text:String=card.body
        if notebook:text=card.context+"\n"+card.title+"  ·  "+card.section+"\n"+text
        lines.add_string(text,face,reader.prefs.definition)
    queue_redraw()

func open_notes() -> void:
    reader.narrator.pause(true)
    reset()
    notebook=true
    position_in_list=0
    prepare()

func action(cmd:String) -> bool:
    if card and not notebook and cmd in ["start_here","pane"]:
        var pos:int=card.offset
        reset()
        reader.narrator.from_word(pos)
        return true
    if card and cmd in ["narrate","focus"]:
        if reader.narrator.sample:reader.narrator.stop()
        else:reader.narrator.preview(card.word,clampi(card.lang-1,0,2))
        return true
    if not modal():
        if cmd=="lookup" or (cmd=="ok" and pad and selected):
            define()
            return true
        if cmd=="back" and pad:
            reset()
            return true
        return false
    if cmd in ["radio","menu","close"]:return false
    if cmd=="back":
        if notebook and card:card={}
        else:reset()
    elif card:
        match cmd:
            "up","down","prev","next":scroll=clampi(scroll+(-1 if cmd in ["up","prev"] else 1),0,last_scroll)
            "mark":toggle()
            "left","right":
                if candidates.size()>1:
                    choice=posmod(choice+(1 if cmd=="right" else -1),candidates.size())
                    select_range()
                    define()
            "ok":
                if notebook:
                    var note:=card
                    reset()
                    reader.revisit(note)
                else:reset()
    elif saved:
        if cmd=="ok":
            card=saved[position_in_list]
            prepare()
        else:position_in_list=clampi(position_in_list+(-1 if cmd in ["up","prev"] else 1),0,saved.size()-1)
    queue_redraw()
    return true

func tap(at:Vector2) -> String:
    for hit in targets:
        if hit.box.has_point(at):
            if hit.index>=0:position_in_list=hit.index
            return hit.cmd
    return "back" if not panel.has_point(at) else ""

func label(x:int,y:int,text:String,pt:int,color:Color,width:int,heading:=false) -> void:
    draw_string(title_face if heading else face,Vector2(x,y),text,HORIZONTAL_ALIGNMENT_LEFT,width,pt,color)

func button(x:int,y:int,width:int,s:String,cmd:String,index:=-1) -> void:
    var box:=Rect2(x,y,width,40)
    targets.append({"box":Rect2(panel.position+box.position,box.size),"cmd":cmd,"index":index})
    draw_rect(box,Color("142426"))
    label(x+10,y+26,s,16,GOLD,width-16)

func _draw() -> void:
    targets.clear()
    self_modulate=Color.WHITE*(reader.prefs.light*.1)
    self_modulate.a=1.
    if selected:
        for rect in selected.rects:
            draw_rect(rect.grow(1),Color("080604"))
            draw_rect(rect,GOLD)
    if pad:
        draw_circle(cursor,6.,Color.BLACK)
        draw_circle(cursor,4.,PAPER)
    if not modal():return
    var x:=size.x-499. if reader.layout.sheet.get_center().x<size.x*.5 else 26.
    if notebook:x=(size.x-472.)*.5
    var h:=minf(492.,size.y-46.)
    if card:h=minf(h,232.+lines.get_size().y+lines.get_line_count()*4.)
    var y:=roundf((size.y-h)*.5)
    if selected and selected.rects:
        var bounds:Rect2=selected.rects[0]
        for rect in selected.rects:bounds=bounds.merge(rect)
        var mark:=bounds.get_center()
        if reader.layout.sheet.position.x>=494.:x=14.
        elif size.x-reader.layout.sheet.end.x>=494.:x=size.x-486.
        elif bounds.position.x>size.x-bounds.end.x:x=maxf(16.,bounds.position.x-496.)
        else:x=minf(size.x-488.,bounds.end.x+24.)
        y=clampf(mark.y-134.,22.,size.y-h-22.)
        if x<bounds.end.x and x+472.>bounds.position.x:
            h=minf(h,maxf(mark.y-74.,size.y-mark.y-48.))
            y=mark.y+12. if mark.y<size.y*.5 else mark.y-h-52.
    panel=Rect2(x,y,472,h)
    draw_set_transform(panel.position.round())
    draw_rect(Rect2(-5,-5,482,h+10),Color("00000066"))
    draw_rect(Rect2(0,0,472,h),Color("081113"))
    draw_rect(Rect2(0,0,472,2),GOLD)
    label(28,38,"V O C A B U L A R Y" if notebook else LANG[card.lang]+"    /    OFFLINE",15,SAGE,330)
    button(397,12,56,"B  ×","back")
    if card:
        button(281,12,107,"Y  Listen","narrate")
        if not notebook:button(157,h-112,150,"L3  Read here","start_here")
        label(28,88,card.word,31,GOLD,412,true)
        var first_y:=109.
        var height:=0.
        var shown:=0
        var n:=lines.get_line_count()
        for i in range(scroll,n):
            var step:=ceilf(lines.get_line_ascent(i)+lines.get_line_descent(i))+4.
            if height+step>h-232.:break
            lines.draw_line(get_canvas_item(),Vector2(28,first_y+height),i,PAPER)
            height+=step
            shown+=1
        last_scroll=scroll+1 if scroll+shown<n else scroll
        if candidates.size()>1:
            button(28,h-112,54,"‹","left")
            button(88,h-112,54,"›","right")
            if notebook:label(154,h-86,"Word  %d / %d"%[choice+1,candidates.size()],15,SAGE,165)
        elif notebook:label(28,h-85,card.date,15,SAGE,220)
        label(316,h-85,"%d / %d"%[scroll+shown,n],15,SAGE,95)
        button(28,h-59,145,"X   Remove" if note_id()>=0 else "X   Save word","mark")
        button(182,h-59,125,"A   Passage" if notebook else "A   Close","ok")
        button(328,h-59,52,"↑","up")
        button(388,h-59,52,"↓","down")
    else:
        label(28,88,"Saved words   ·   "+str(saved.size()),26,GOLD,412,true)
        if not saved:label(28,155,"Open a definition and press X to keep it.",18,PAPER,420)
        var start:=maxi(0,position_in_list-2)
        for i in range(start,mini(saved.size(),start+6)):
            var top:=108+(i-start)*48
            button(28,top,414,("›   " if i==position_in_list else "    ")+saved[i].word+"     ·     "+saved[i].title,"ok",i)
        button(28,h-59,100,"↑","up")
        button(134,h-59,100,"↓","down")
        label(260,h-33,"A   Open   ·   B   Back",16,SAGE,200)
