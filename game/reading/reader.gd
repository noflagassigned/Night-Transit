extends Control
## A personal shelf over the live window. No reading data goes in seat saves.
signal closed
signal presentation_changed
signal backdrop_changed
signal controls_requested(radio:bool)
signal station_requested(direction:int)
signal center_requested
signal share_requested
signal manual_translation_started
signal bedtime
var narrator:=preload("res://reading/narrator.gd").new()
var phone_shared:=false
const Shelf=preload("res://reading/shelf.gd")
const Layout=preload("res://reading/layout.gd")
const Art=preload("res://reading/art.gd")
var parallel:=preload("res://reading/parallel.gd").new()
var words:=preload("res://reading/words.gd").new()
const PAPER=0
const OLED=1
const CLEAR=2
const DISPLAY=["pane","side","paper","blur","still","light","glance","done"]
const DISPLAY_LABELS=["View","Page side","Background","Text area blur","Motion","Reading light","Look outside","Resume reading"]
const DISPLAY_SIZE=Vector2(408.,554.)
const DEFAULTS={"split":2,"english":3,"chinese":4,"glass":1,"dictionary":0,"definition":19,"pane":0,"side":1,"paper":PAPER,"blur":0,"width":2,"size":2,"spacing":1,"margin":1,"face":0,"light":9,"focus":0,"still":0}
const LIMITS={"split":4,"english":8,"chinese":8,"glass":1,"dictionary":4,"definition":26,"pane":1,"side":1,"paper":2,"blur":2,"width":4,"size":6,"spacing":2,"margin":2,"face":1,"light":10,"focus":1,"still":1}
const TOOLS=["chapters","marks","size","width","display","spacing","margin","face","light","focus","dictionary","definition","notes","parallel","share_phone","narrate","shelf"]
const LABELS=["Chapters","Bookmarks","Type size","Page width","Page & window","Line spacing","Margins","Typeface","Reading light","Focus mode","Dictionary","Definition size","Vocabulary","Parallel reading","Share / stop phone","Read aloud","Back to shelf"]
const SHELF_ROWS=5
const LIST_ROWS=8
const PAD={JOY_BUTTON_B:"back",JOY_BUTTON_START:"menu",JOY_BUTTON_BACK:"radio",JOY_BUTTON_RIGHT_STICK:"center",JOY_BUTTON_A:"ok",
    JOY_BUTTON_LEFT_STICK:"pane",JOY_BUTTON_X:"mark",JOY_BUTTON_Y:"focus",JOY_BUTTON_LEFT_SHOULDER:"prev",JOY_BUTTON_RIGHT_SHOULDER:"next",
    JOY_BUTTON_DPAD_UP:"up",JOY_BUTTON_DPAD_DOWN:"down",JOY_BUTTON_DPAD_LEFT:"left",JOY_BUTTON_DPAD_RIGHT:"right"}
const KEYS={KEY_N:"narrate",KEY_T:"parallel",KEY_ESCAPE:"back",KEY_BACKSPACE:"back",KEY_ENTER:"ok",KEY_KP_ENTER:"ok",KEY_SPACE:"next",
    KEY_X:"mark",KEY_F:"focus",KEY_LEFT:"left",KEY_RIGHT:"right",KEY_UP:"up",KEY_DOWN:"down",
    KEY_PAGEUP:"prev",KEY_PAGEDOWN:"next",KEY_R:"radio",KEY_B:"close",KEY_TAB:"menu",KEY_HOME:"center",
    KEY_V:"pane",KEY_H:"glance",KEY_P:"side",KEY_MINUS:"narrower",KEY_EQUAL:"wider",KEY_BRACKETLEFT:"tune_down",KEY_BRACKETRIGHT:"tune_up"}
var art:=Art.new()
var layout:=Layout.new()
var root_dir:=""
var save_path:=""
var session:=0
var worker:Thread
var job:=""
var job_session:=0
var poll:=0.
var cache:={}
const Archive=preload("res://reading/archive.gd")
var all_rows:=[]
var collection:=[]
var personal:=[]
var archive_open:=false
var rows:=[]
var selected:=0
var index:=0
var mode:="shelf"
var book:={}
var chapter:=0
var offset:=0
var page:=0
var prefs:=DEFAULTS.duplicate()
var history:={}
var last:=""
var marks:=[]
var note:=""
var note_time:=0.
var help_time:=0.
var controls_time:=0.
var drag_id:=-1
var drag_start:=Vector2.ZERO
var picker:FileDialog
var queued_files:=PackedStringArray()
var queued_book:=""
var passage:={}
var echo_left:=0.
var echo_action:=""
var echo_source:=""
var picker_active:=false

func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter=Control.MOUSE_FILTER_IGNORE
    add_child(art)
    add_child(narrator)
    add_child(words)
    add_child(parallel)
    resized.connect(reflow)
    get_window().files_dropped.connect(dropped)
    hide()
    set_process(false)

func _exit_tree() -> void:
    if worker:worker.wait_to_finish()

func begin(folder:String="",state_file:String="") -> void:
    session+=1
    var location:=folder
    if location=="":
        location="user://Books" if OS.has_feature("editor") else OS.get_executable_path().get_base_dir().path_join("Books")
    if location!=root_dir:
        root_dir=location
        rows=[]
        all_rows=[]
        collection=[]
        personal=[]
        archive_open=false
        cache={}
        selected=0
    save_path=state_file if state_file!="" else "user://reading-01.json"
    restore()
    words.load_notes()
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(root_dir))
    mode="shelf"
    drag_id=-1
    echo_left=0.
    note_time=0.
    help_time=5.
    controls_time=0.
    show()
    set_process(true)
    reflow()
    refresh()

func leave() -> void:
    narrator.stop()
    phone_shared=false
    parallel.close()
    words.reset()
    words.lex.use(0)
    session+=1
    if not book.is_empty():remember()
    hide()
    layout.pages.clear()
    book={}
    marks=[]
    drag_id=-1
    queued_files.clear()
    queued_book=""
    passage={}
    if not worker:set_process(false)
    closed.emit()
    presentation_changed.emit()

func message(value:String) -> void:
    note=value
    note_time=4.
    art.queue_redraw()

func restore() -> void:
    prefs=DEFAULTS.duplicate()
    history={}
    last=""
    if not FileAccess.file_exists(save_path):return
    var parsed=JSON.parse_string(FileAccess.get_file_as_string(save_path))
    if not parsed is Dictionary:return
    if parsed.get("prefs") is Dictionary:
        for key in DEFAULTS:
            if key=="dictionary":continue
            var value=parsed.prefs.get(key)
            if value is float or value is int:prefs[key]=clampi(int(value),2 if key=="light" else (16 if key=="definition" else 0),LIMITS[key])
    if parsed.get("history") is Dictionary:history=parsed.history
    if parsed.get("last") is String:last=parsed.last

func remember() -> void:
    if book.is_empty():return
    last=book.id
    history[last]={"narration":narrator.snapshot(),"dictionary":prefs.dictionary,"chapter":chapter,"offset":offset,"marks":marks,"fraction":progress()}
    var temp:=save_path+".tmp"
    var f:=FileAccess.open(temp,FileAccess.WRITE)
    if f:
        f.store_string(JSON.stringify({"prefs":prefs,"last":last,"history":history}))
        f.flush()
        var status:=f.get_error()
        f.close()
        if status==OK and DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),ProjectSettings.globalize_path(save_path))==OK:return
    message("Could not save this reading position.")

func progress() -> float:
    if chapter==book.sections.size()-1 and layout.following<0 and page==layout.pages.size()-1:return 1.
    return float(book.sections[chapter].start+offset)/float(book.length)

func launch(kind:String,task:Callable) -> void:
    if worker:return
    job=kind
    job_session=session
    worker=Thread.new()
    if worker.start(task,Thread.PRIORITY_LOW)!=OK:
        worker=null
        job=""
        message("Could not start the book reader.")
    art.queue_redraw()

func section_rows(archive:bool,focus_id:String="") -> void:
    archive_open=archive and not collection.is_empty()
    rows=collection if archive_open else personal
    selected=clampi(selected,0,maxi(0,rows.size()-1))
    for i in rows.size():
        if rows[i].id==focus_id and focus_id!="":selected=i
    art.hits.clear()
    art.queue_redraw()

func refresh(force:bool=false) -> void:
    poll=2.5
    if not worker:
        launch("scan",Shelf.scan.bind(root_dir,{} if force else cache))

func finish() -> void:
    var result=worker.wait_to_finish()
    worker=null
    var kind:=job
    job=""
    if not visible:
        set_process(false)
        return
    if job_session!=session:
        refresh()
        return
    if not result is Dictionary or not result.has("error"):
        message("Unable to read that file.")
    elif result.error!="":
        passage={}
        message(result.error)
    elif kind=="open":
        book=result
        var target:=passage
        passage={}
        var item=history.get(book.id,{})
        if not item is Dictionary:item={}
        narrator.restore(item)
        prefs.dictionary=clampi(int(item.get("dictionary",0)),0,4)
        marks=[]
        if item.get("marks") is Array:
            for pair in item.marks:
                if pair is Array and pair.size()==2 and str(pair[0]).is_valid_float() and str(pair[1]).is_valid_float():
                    var chap:=int(pair[0])
                    if chap>=0 and chap<book.sections.size():
                        marks.append([chap,clampi(int(pair[1]),0,book.sections[chap].length-1)])
        mode="page"
        note_time=0.
        if target.get("id")==book.id:jump(int(target.chapter),int(target.offset))
        else:jump(int(str(item.get("chapter",0))),int(str(item.get("offset",0))))
        presentation_changed.emit()
    else:
        var focus_id:String=result.get("focus","")
        if focus_id=="":focus_id=rows[selected].id if selected<rows.size() else last
        var first_scan:=all_rows.is_empty()
        all_rows=result.rows
        cache=result.cache
        collection=all_rows.filter(func(v):return v.id in Archive.EDITIONS)
        personal=all_rows.filter(func(v):return v.id not in Archive.EDITIONS)
        var order:=Archive.EDITIONS.keys()
        collection.sort_custom(func(a,b):return order.find(a.id)<order.find(b.id))
        if first_scan or kind=="copy":
            archive_open=focus_id in Archive.EDITIONS or (first_scan and not personal.any(func(v):return focus_id!="" and v.id==focus_id))
        section_rows(archive_open,focus_id)
        if kind=="copy":message(result.message)
    if not queued_files.is_empty():
        var paths:=queued_files
        queued_files=PackedStringArray()
        launch("copy",Shelf.import_files.bind(root_dir,paths,cache))
    elif queued_book!="":
        var path:=queued_book
        queued_book=""
        launch("open",Shelf.load_book.bind(path))
    art.queue_redraw()

func _process(dt:float) -> void:
    if worker and not worker.is_alive():finish()
    if not visible:return
    if not parallel.active:words.tick(dt)
    parallel.tick(dt)
    poll-=dt
    echo_left=maxf(0.,echo_left-dt)
    if mode=="shelf" and not worker and not picker_active and poll<=0.:refresh()
    if note_time>0.:
        note_time-=dt
        if note_time<=0.:art.queue_redraw()
    if controls_time>0.:
        controls_time=maxf(0.,controls_time-dt)
        if controls_time==0.:art.queue_redraw()
    if help_time>0.:
        help_time-=dt
        if help_time<.55 and mode=="page":art.queue_redraw()

func dropped(paths:PackedStringArray) -> void:
    if not visible or mode!="shelf" or paths.is_empty():return
    if worker:queued_files.append_array(paths)
    else:launch("copy",Shelf.import_files.bind(root_dir,paths,cache))

func choose() -> void:
    if picker_active or job in ["open","copy"]:return
    if not picker:
        picker=FileDialog.new()
        picker.access=FileDialog.ACCESS_FILESYSTEM
        picker.use_native_dialog=true
        picker.file_mode=FileDialog.FILE_MODE_OPEN_FILES
        picker.title="Add books to Night Transit"
        picker.filters=PackedStringArray(["*.epub ; EPUB books"])
        add_child(picker)
        picker.canceled.connect(func():picker_active=false)
        picker.files_selected.connect(func(paths):picker_active=false; dropped(paths))
    picker_active=true
    picker.popup_centered_ratio(.78)

func reflow() -> void:
    parallel.cancel_drag()
    words.reset()
    layout.geometry(size,prefs)
    if not book.is_empty():
        var part:Dictionary=book.sections[chapter]
        if not part.has("han"):
            var han:=RegEx.create_from_string("[\\x{3400}-\\x{9fff}]")
            part.han=part.blocks.any(func(block):return han.search(block.text)!=null)
        page=layout.typeset(part,prefs,offset)
    art.queue_redraw()
    if visible:backdrop_changed.emit()

func jump(section:int,anchor:int=0) -> void:
    chapter=clampi(section,0,book.sections.size()-1)
    offset=book.sections[chapter].length-1 if anchor<0 else clampi(anchor,0,book.sections[chapter].length-1)
    reflow()
    if anchor<0:
        page=layout.pages.size()-1
        offset=layout.pages[page][0].offset
    remember()

func revisit(note:Dictionary) -> void:
    narrator.stop()
    if worker:return
    if note.id==book.id:
        jump(int(note.chapter),int(note.offset))
        return
    for row in all_rows:
        if row.id==note.id:
            section_rows(row.id in Archive.EDITIONS,row.id)
            remember()
            passage=note
            launch("open",Shelf.load_book.bind(row.path))
            return
    message("Return this book to the shelf to revisit the passage.")

func turn(way:int) -> void:
    narrator.pause(true)
    parallel.cancel_drag()
    words.reset()
    var to:=page+way
    if to<0 or to>=layout.pages.size():
        var adjacent:=layout.previous if way<0 else layout.following
        if adjacent>=0:
            jump(chapter,adjacent)
            offset=layout.pages[page][0].offset
            remember()
        elif chapter+way<0 or chapter+way>=book.sections.size():
            message("Beginning of the book" if way<0 else "End of the book")
        else:jump(chapter+way,-1 if way<0 else 0)
    else:
        page=to
        offset=layout.pages[page][0].offset
        remember()
    art.queue_redraw()

func flag() -> int:
    for i in marks.size():
        if marks[i][0]!=chapter or marks[i][1]<=layout.previous:continue
        if layout.following>=0 and marks[i][1]>=layout.following:continue
        if layout.locate(marks[i][1])==page:return i
    return -1

func mark() -> void:
    var at:=flag()
    if at<0:
        marks.append([chapter,offset])
        marks.sort_custom(func(a,b):return a[0]<b[0] or (a[0]==b[0] and a[1]<b[1]))
        message("Bookmark placed")
    else:
        marks.remove_at(at)
        message("Bookmark removed")
    remember()

func setting(key:String) -> String:
    match key:
        "dictionary":return words.Lexicon.LABELS[prefs.dictionary]
        "definition":return str(prefs.definition)+" px"
        "pane":return "Window only" if prefs.pane else "Cabin"
        "side":return "Right" if prefs.side else "Left"
        "paper":return ["Paper","OLED black","Transparent"][prefs.paper]
        "blur":return ["Off","Soft","Strong"][prefs.blur] if prefs.paper==CLEAR else "Off"
        "width":return str(Layout.WIDTHS[prefs.width])+"%"
        "size":return str(Layout.SIZES[prefs.size])+" px"
        "spacing":return ["Close","Regular","Airy"][prefs.spacing]
        "margin":return ["Narrow","Regular","Wide"][prefs.margin]
        "face":return ["Serif","Sans"][prefs.face]
        "light":return "%d%%"%(prefs.light*10)
        "still":return "Still" if prefs.still else "Moving"
        "focus":return "On" if prefs.focus else "Off"
    return ""

func adjust(key:String,direction:int) -> void:
    words.reset()
    var old_focus:int=prefs.focus
    if key in ["pane","side","paper","blur"]:prefs.focus=0
    if key=="blur" and prefs.paper!=CLEAR:
        prefs.paper=CLEAR
        prefs.blur=1
    elif key in ["paper","blur","dictionary"]:
        prefs[key]=posmod(prefs[key]+direction,LIMITS[key]+1)
    elif LIMITS[key]==1:prefs[key]=1-prefs[key]
    else:prefs[key]=clampi(prefs[key]+direction,2 if key=="light" else (16 if key=="definition" else 0),LIMITS[key])
    if key in ["size","width","spacing","margin","face","dictionary"]:reflow()
    elif key=="side" or old_focus!=prefs.focus:layout.geometry(size,prefs)
    if key in ["focus","still","pane"] or old_focus!=prefs.focus:presentation_changed.emit()
    elif key in ["paper","blur","side"]:backdrop_changed.emit()
    remember()
    art.queue_redraw()

func go(next:String,pos:int=0) -> void:
    if next in ["chapters","marks","shelf"]:narrator.pause(true)
    parallel.cancel_drag()
    words.reset()
    mode=next
    art.hits.clear()
    controls_time=0.
    index=pos
    help_time=4.
    art.queue_redraw()
    presentation_changed.emit()

func tool(direction:int) -> void:
    var key:String=TOOLS[index]
    match key:
        "narrate":go("narrate")
        "share_phone":
            go("page")
            share_requested.emit()
        "parallel":
            go("page")
            parallel.open_paragraph()
        "notes":
            go("page")
            words.open_notes()
        "display":go("display")
        "chapters":go("chapters",chapter)
        "marks":
            if marks.is_empty():message("Use X on a page to place a bookmark.")
            else:go("marks")
        "shelf":
            narrator.stop()
            remember()
            layout.pages.clear()
            book={}
            go("shelf")
            refresh()
        _:adjust(key,direction)

func full_black() -> bool:
    return prefs.focus==1 and mode not in ["shelf","display","glance"]

func window_only() -> bool:
    return visible and (mode=="glance" or (prefs.pane==1 and mode!="shelf" and not full_black()))

func text_only() -> bool:
    return visible and mode in ["page","display"] and not full_black() and prefs.paper==CLEAR

func page_rect() -> Rect2:
    if mode!="display":return layout.sheet
    # Fit a preview beside the controls without reflowing or losing the passage.
    var space:=size.x-DISPLAY_SIZE.x-110.
    var scaled:=layout.sheet.size*minf(1.,space/layout.sheet.size.x)
    var x:=size.x-40.-scaled.x if prefs.side else 40.
    return Rect2(Vector2(x,(size.y-scaled.y)*.5).round(),scaled)

func display_action(direction:int) -> void:
    var key:String=DISPLAY[index]
    match key:
        "glance":go("glance")
        "done":go("page")
        _:adjust(key,direction)

func live_view() -> bool:
    return visible and mode=="page" and not prefs.focus and not prefs.still

func act(action:String) -> void:
    if action=="":return
    if action=="narrate" and mode=="page" and not parallel.active:
        if words.card:words.action("narrate")
        elif not words.modal():go("narrate")
        return
    if mode=="page" and parallel.action(action):return
    if mode=="page" and words.action(action):return
    if mode=="page" and action=="ok" and narrator.running:
        go("options",TOOLS.find("narrate"))
        return
    if mode=="narrate" and action not in ["back","menu","radio","close","narrate"]:
        narrator.action(action)
        return
    if mode=="narrate" and action=="narrate":
        go("page")
        return
    if action=="parallel":
        if mode=="page":parallel.open_paragraph()
        return
    if parallel.gesture!="":parallel.cancel_drag()
    if mode=="glance":
        go("narrate" if narrator.running else "page")
        return
    if action in ["pane","side","glance"]:
        if mode=="page":
            if action=="glance":go("glance")
            else:adjust(action,1)
        return
    if action=="reveal":
        controls_time=4.
        art.queue_redraw()
        return
    if action in ["menu","radio"]:
        if not book.is_empty():controls_requested.emit(action=="radio")
        elif action=="radio":refresh(true)
        else:leave()
        return
    if action in ["center","narrower","wider","tune_up","tune_down"]:
        if mode!="page":return
        if action=="center":
            if live_view():center_requested.emit()
        elif action in ["narrower","wider"]:
            adjust("width",1 if action=="wider" else -1)
        else:station_requested.emit(1 if action=="tune_up" else -1)
        return
    if action=="close":
        leave()
        return
    if action=="back":
        match mode:
            "shelf","page":leave()
            "chapters","marks":go("options",1 if mode=="marks" else 0)
            _:go("page")
        return
    if job in ["open","copy"]:return
    var way:=-1 if action in ["prev","left","up"] else 1
    match mode:
        "shelf":
            if action in ["left","right","change_shelf"] and not collection.is_empty():
                selected=0
                section_rows(not archive_open)
                return
            match action:
                "mark":choose()
                "focus":
                    if OS.shell_open(ProjectSettings.globalize_path(root_dir))!=OK:message("Open Books beside NightTransit.exe.")
                "refresh":refresh(true)
                "ok":
                    if rows.is_empty():choose()
                    elif rows[selected].error!="":message(rows[selected].error)
                    else:
                        if worker:queued_book=rows[selected].path
                        else:launch("open",Shelf.load_book.bind(rows[selected].path))
                _:
                    if not rows.is_empty():
                        selected=clampi(selected+way*(1 if action in ["up","down"] else SHELF_ROWS),0,rows.size()-1)
        "page":
            match action:
                "prev","next","left","right":turn(way)
                "up","down":station_requested.emit(-way)
                "mark":mark()
                "focus":adjust("focus",1)
                "ok":go("options")
                "shelf":
                    index=TOOLS.size()-1
                    tool(1)
        "options":
            match action:
                "up","down":index=posmod(index+way,TOOLS.size())
                "left","right","prev","next":
                    if TOOLS[index] in LIMITS:tool(way)
                "ok":tool(1)
        "display":
            match action:
                "up","down":index=posmod(index+way,DISPLAY.size())
                "left","right","prev","next":
                    if DISPLAY[index] in LIMITS:display_action(way)
                "ok":display_action(1)
        "chapters","marks":
            var count:int=marks.size() if mode=="marks" else book.sections.size()
            if action=="ok":
                narrator.stop()
                if mode=="marks":jump(marks[index][0],marks[index][1])
                else:jump(index)
                go("page")
            elif action in ["up","down","prev","next","left","right"]:
                index=clampi(index+way*(1 if action in ["up","down"] else LIST_ROWS),0,count-1)
    art.queue_redraw()

func press_at(pos:Vector2) -> String:
    if words.modal():return words.tap(pos)
    if mode=="glance":return "back"
    for hit in art.hits:
        if hit.rect.has_point(pos):
            if hit.index>=0:
                if mode=="shelf":selected=hit.index
                else:index=hit.index
            return hit.action
    if mode=="page":
        var leaf:=layout.sheet
        if not leaf.has_point(pos):return "ok" if prefs.focus else ""
        if text_only() and (pos.y-leaf.position.y<60. or leaf.end.y-pos.y<54.):return "reveal"
        words.hover(pos)
        if words.selected:return "lookup"
        var pct:float=(pos.x-leaf.position.x)/leaf.size.x
        return "prev" if pct<.33 else ("next" if pct>.67 else "ok")
    return ""

func handle(event:InputEvent) -> void:
    if picker_active:return
    if parallel.capture(event):return
    if event is InputEventMouseMotion:
        words.hover(event.position)
        return
    var action:=""
    var source:=""
    if event is InputEventJoypadButton and event.pressed:
        action=PAD.get(event.button_index,"")
        source="pad"+str(event.device)
    elif event is InputEventKey and event.pressed and not event.echo:
        action=KEYS.get(event.keycode,"")
        source="key"
    elif event is InputEventMouseButton and event.device!=InputEvent.DEVICE_ID_EMULATION and event.pressed:
        source="mouse"
        match event.button_index:
            MOUSE_BUTTON_LEFT:action=press_at(event.position)
            MOUSE_BUTTON_RIGHT:action="back"
            MOUSE_BUTTON_WHEEL_DOWN:action="next" if mode=="page" else "down"
            MOUSE_BUTTON_WHEEL_UP:action="prev" if mode=="page" else "up"
    elif event is InputEventScreenTouch and event.device!=InputEvent.DEVICE_ID_EMULATION:
        if event.pressed:
            drag_id=event.index
            drag_start=event.position
        elif event.index==drag_id:
            source="touch"
            drag_id=-1
            var distance:float=event.position.x-drag_start.x
            if mode=="glance":action="back"
            elif absf(distance)>48.:action="prev" if distance>0 else "next"
            elif drag_start.distance_to(event.position)<28.:action=press_at(event.position)
    if action=="":return
    if echo_left>0. and source!=echo_source and (action==echo_action or source in ["touch","mouse"]):return
    echo_left=.16
    echo_action=action
    echo_source=source
    act(action)
