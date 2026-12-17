extends SceneTree
## Run on an isolated copy of the five allowed books plus the sample.
## Never capture a manuscript page or log its contents.
var seat
var r
var failures:=0

func _initialize() -> void:run.call_deferred()

func verify(ok:bool,what:String) -> void:
    if ok:print("PASS ",what)
    else:
        failures+=1
        push_error("FAIL "+what)

func settle() -> void:
    while r.worker:await process_frame

func shot(label:String) -> void:
    if DisplayServer.get_name()=="headless" or OS.get_environment("NIGHT_CAPTURES")=="":return
    await process_frame
    await RenderingServer.frame_post_draw
    var path:=OS.get_environment("NIGHT_CAPTURES").path_join(label+".png")
    verify(root.get_texture().get_image().save_png(path)==OK,label)

func pad(code:JoyButton) -> void:
    for pressed in [true,false]:
        var event:=InputEventJoypadButton.new()
        event.button_index=code
        event.pressed=pressed
        r.handle(event)

func run() -> void:
    seat=load("res://night.tscn").instantiate()
    seat.test_mode=true
    root.add_child(seat)
    seat.entrance=1.
    seat.settings.quality=3
    seat.apply_picture()
    seat.cabin.route.set_region(13)
    for i in 50:seat._process(.05)
    seat.show_books()
    r=seat.reader
    await settle()
    verify(r.archive_open and r.rows.size()==5 and r.personal.size()==1,"five collection editions separate from sample")
    if failures:
        quit(1)
        return
    await shot("Archive State Library")
    for i in 5:
        var row:Dictionary=r.rows[i]
        var book:Dictionary=r.Shelf.load_book(row.path)
        verify(book.error=="" and book.sections.size()>0 and book.title+".epub"==row.path.get_file() and book.id==r.Archive.EDITIONS.keys()[i] and book.language==("es" if i==4 else "en"),"read edition %d with matching title and language"%i)
    pad(JOY_BUTTON_DPAD_RIGHT)
    verify(not r.archive_open and r.rows.size()==1,"right to personal shelf")
    r.refresh(true)
    await settle()
    verify(not r.archive_open,"rescan preserves shelf")
    pad(JOY_BUTTON_DPAD_LEFT)
    verify(r.archive_open and r.rows.size()==5,"left to collection")
    pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_A)
    await settle()
    verify(r.mode=="page" and r.book.id==r.Archive.EDITIONS.keys()[1],"controller opens collection")
    r.act("next")
    var anchor:int=r.offset
    var part:int=r.chapter
    r.act("mark")
    r.act("shelf")
    await settle()
    r.act("ok")
    await settle()
    verify((anchor>0 or part>0) and r.chapter==part and r.offset==anchor and r.flag()>=0,"bookmark and page survive shelf return")
    r.leave()
    seat.command("quit")
    if failures:quit(1)
