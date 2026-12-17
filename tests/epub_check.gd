extends SceneTree
const Epub=preload("res://reading/epub.gd")
const Reader=preload("res://reading/reader.gd")
var hits:=0
var failed:=0
var r
var folder:=OS.get_environment("NIGHT_FIXTURES")

func _initialize() -> void:
    call_deferred("run")

func check(ok:bool,what:String) -> void:
    if not ok:
        push_error("FAIL "+what)
        failed+=1
    else:
        print("PASS ",what)
        hits+=1

func settle() -> void:
    while r.worker:await process_frame

func run() -> void:
    if folder=="":
        quit(2)
        return
    var books:=folder.path_join("Books")
    var state:=folder.path_join("positions.json")
    for stem in ["bad","unsafe","fixed","protected","large","broken","empty"]:
        var problem=Epub.new().read_book(folder.path_join(stem+".epub"),true)
        check(problem.error!="","reject "+stem+" book")
    var a=Epub.new().read_book(books.path_join("one.epub"),true)
    check(a.error=="" and a.sections.size()==3 and a.sections[0].title=="The blue cup" and a.sections[2].title=="Breakfast","EPUB spine controls order")
    # A 4.3 reader save has no width. Preserve the existing preferences.
    var old_state:=FileAccess.open(state,FileAccess.WRITE)
    old_state.store_string(JSON.stringify({"prefs":{"light":7,"size":2},"history":{}}))
    old_state.close()
    r=Reader.new()
    root.add_child(r)
    r.begin(books,state)
    await settle()
    check(r.prefs.paper==r.PAPER and r.prefs.side==1 and r.prefs.pane==0 and r.prefs.blur==0,"legacy saves keep a right-side book in the cabin")
    check(r.prefs.light==7 and r.prefs.width==2,"4.3 save keeps its reading light and gets the original width")
    check(r.rows.size()==1,"recognise .EPUB and deduplicate exact copies")
    var outside:=folder.path_join("novella.epub")
    r.dropped(PackedStringArray([outside,outside]))
    await settle()
    check(r.rows.size()==2 and r.rows[r.selected].author=="L. Rossi","import local files and select new title")
    r.act("ok")
    await settle()
    check(r.mode=="page" and r.book.sections[0].title=="La città","open Italian EPUB")
    var first=r.book.sections[0].blocks
    check(first[1].text=="L’ultimo treno è partito. È già tardi." and first[1].marks.size()==2,"accented text and italic spans")
    check(first[2].text=="Caffè & tè.","omit scripts and styles")
    r.turn(1)
    check(r.chapter==1 and r.offset==0,"cross chapter boundary")
    r.turn(-1)
    check(r.chapter==0 and r.page==0,"return to preceding chapter")
    r.jump(1,34000)
    var old_page:int=r.page
    var anchor:int=r.offset
    r.act("mark")
    r.adjust("size",1)
    r.adjust("margin",1)
    r.adjust("spacing",1)
    check(r.offset==anchor and r.flag()>=0,"reflow around original text anchor")
    var widths:=[]
    var valid:=true
    for i in r.layout.WIDTHS.size():
        r.prefs.width=i
        r.reflow()
        widths.append(r.layout.sheet.size.x)
        if r.offset!=anchor or r.flag()<0 or r.layout.body_width<=0:valid=false
    check(valid and widths==[512.,627.,742.,858.,973.],"five widths preserve the marked passage")
    r.adjust("width",-1)
    r.layout.geometry(Vector2(1280,800),r.prefs)
    var index:int=r.layout.typeset(r.book.sections[1],r.prefs,anchor)
    check(r.layout.pages[index][0].offset<=anchor and (index+1==r.layout.pages.size() or r.layout.pages[index+1][0].offset>anchor),"anchor remains visible at 800p")
    r.adjust("side",1)
    r.adjust("pane",1)
    r.adjust("blur",1)
    check(r.text_only() and r.prefs.blur==1,"enabling blur from paper selects transparent text")
    r.act("back")
    r.queue_free()
    await process_frame
    r=Reader.new()
    root.add_child(r)
    r.begin(books,state)
    await settle()
    r.act("ok")
    await settle()
    check(r.chapter==1 and r.offset==anchor and r.flag()>=0 and r.prefs.size==3,"resume with bookmark and settings after reopening")
    check(r.prefs.side==0 and r.window_only() and r.text_only() and r.prefs.blur==1,"side, view, background and blur survive reopening")
    check(r.prefs.width==3,"reading width persists on restart")
    r.jump(1)
    var turns:=0
    var last:=-1
    var sequential:=true
    while r.offset>last and turns<300:
        last=r.offset
        r.turn(1)
        turns+=1
        if r.offset<last:sequential=false
    check(sequential and turns<300 and r.progress()==1. and turns>old_page,"large chapter turns and end stop")
    r.jump(1,-1)
    var boundary:int=r.layout.previous
    r.page=0
    r.turn(-1)
    check(r.offset<=boundary and r.offset>0,"previous chunk preserves the adjacent page")
    r.act("ok")
    r.act("down")
    r.act("ok")
    r.act("ok")
    check(r.offset==anchor and r.flag()==0,"jump to saved bookmark")
    r.act("mark")
    check(r.marks.is_empty(),"remove bookmark")
    check(r.words.language()==2,"automatic Spanish from regional OPF tag")
    r.prefs.dictionary=3
    r.remember()
    var destination={"id":r.book.id,"chapter":r.chapter,"offset":r.offset}
    r.act("shelf")
    await settle()
    for i in r.rows.size():
        if r.rows[i].id!=destination.id:r.selected=i
    r.act("ok")
    await settle()
    check(r.words.language()==1 and r.prefs.dictionary==0,"English book has its own dictionary setting")
    r.revisit(destination)
    await settle()
    check(r.book.id==destination.id and r.chapter==1 and r.offset==anchor,"vocabulary returns across EPUBs to the correct passage")
    check(r.prefs.dictionary==3,"book-specific language override restored")
    r.act("shelf")
    await settle()
    DirAccess.copy_absolute(folder.path_join("fixed.epub"),books.path_join("new.epub"))
    r._process(3.)
    await settle()
    check(r.rows.size()==3,"folder changes are detected without a manual refresh")
    r.selected=0
    for i in r.rows.size():
        if r.rows[i].path.ends_with("novella.epub"):r.selected=i
    DirAccess.rename_absolute(books.path_join("novella.epub"),books.path_join("renamed.epub"))
    r.act("ok")
    await settle()
    check(r.mode=="shelf" and r.note_time>0.,"missing file leaves shelf usable")
    DirAccess.rename_absolute(books.path_join("renamed.epub"),books.path_join("novella.epub"))
    r.leave()
    print("BOOK CHECK COMPLETE ",hits," passed, ",failed," failed")
    quit(1 if failed else 0)
