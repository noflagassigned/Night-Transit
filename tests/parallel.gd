extends SceneTree
## Use the real offline model and game input path on synthetic paragraphs.
var errors:=0
var seat
var r
var desk
var view
var folder:=OS.get_environment("NIGHT_CAPTURES")

func _initialize() -> void:run.call_deferred()

func check(ok:bool,title:String) -> void:
    if ok:print("PASS ",title)
    else:
        push_error("FAIL "+title)
        errors+=1

func show_view(id:String) -> void:
    if DisplayServer.get_name()=="headless" or folder=="":return
    await process_frame
    await RenderingServer.frame_post_draw
    root.get_texture().get_image().save_png(folder+"/"+id+".png")

func point_at(word:String) -> Vector2:
    var ts:=TextServerManager.get_primary_interface()
    for row in r.layout.pages[r.page]:
        var at:int=row.block.text.find(word)
        var bounds:Vector2i=row.p.get_line_range(row.n)
        if at<bounds.x or at>=bounds.y:continue
        var rect:=ts.shaped_text_get_selection(row.p.get_line_rid(row.n),at,at+1)
        if rect.size():
            return r.layout.sheet.position+Vector2(r.layout.inset+(rect[0].x+rect[0].y)/2.,row.y+row.p.get_line_ascent(row.n)*.7)
    return Vector2.ZERO

func button(id:int,state:bool) -> void:
    var event:=InputEventJoypadButton.new()
    event.button_index=id
    event.device=4
    event.pressed=state
    seat._input(event)

func pad(id:int) -> void:
    button(id,true)
    button(id,false)

func click(at:Vector2,state:bool,touch:=false) -> void:
    var event=InputEventScreenTouch.new() if touch else InputEventMouseButton.new()
    if not touch:event.button_index=MOUSE_BUTTON_LEFT
    event.pressed=state
    event.position=at
    seat._input(event)

func complete() -> void:
    var deadline:=Time.get_ticks_msec()+15000
    while view.engine.pid>0 and Time.get_ticks_msec()<deadline:
        await process_frame
        view.tick(.03)
    check(view.engine.error=="" and view.engine.result!="","offline response "+view.engine.error)

func run() -> void:
    seat=load("res://night.tscn").instantiate()
    seat.test_mode=true
    root.add_child(seat)
    seat.entrance=1.
    seat.set_process(false)
    for i in 15:seat._process(.05)
    seat.show_books()
    r=seat.reader
    while r.worker:await process_frame
    r.set_process(false)
    r.save_path="user://parallel-%d.json"%OS.get_process_id()
    r.prefs=r.DEFAULTS.duplicate()
    desk=r.words
    desk.saved=[]
    view=r.parallel
    var sentences:=["The night train passed through a small village. She sat beside the window, watching the lights drift out of sight.","At half past two a lamp came on above the bakery.","He opened the curtains and looked at the river."]
    var blocks:=[]
    var offset:=0
    for s in sentences:
        blocks.append({"text":s,"start":offset,"heading":false,"marks":[]})
        offset+=s.length()+1
    r.book={"id":"parallel","title":"The Last Window","language":"en","sections":[{"blocks":blocks,"length":offset,"chunks":[0],"title":"The river"}]}
    r.mode="page"
    r.help_time=0.
    r.jump(0)
    var a:=point_at("The")
    var b:=point_at("village")
    check(a!=Vector2.ZERO and b!=Vector2.ZERO,"shaped endpoints")
    click(b,true)
    click(a,false)
    check(view.active and view.source=="The night train passed through a small village","backward mouse drag")
    await complete()
    check("村" in view.engine.result,"Chinese passage")
    await show_view("selection")
    pad(JOY_BUTTON_X)
    desk.load_notes()
    check(desk.saved.size()==1 and desk.saved[0].context==view.source and desk.saved[0].body==view.engine.result,"local bilingual notebook")
    pad(JOY_BUTTON_B)
    check(not view.active and r.art.visible and r.offset==0,"B restores unmodified page")
    var executable:=OS.get_environment("NIGHT_PYTHON")
    OS.set_environment("NIGHT_PYTHON","/missing-worker")
    click(a,true,true)
    view.tick(.45)
    click(b,false,true)
    check(view.engine.cached and "村" in view.engine.result,"long touch reads cache with no worker")
    pad(JOY_BUTTON_B)
    r.act("parallel")
    check(view.active and view.engine.error!="" and view.engine.pid<0,"missing pack explains setup")
    OS.set_environment("NIGHT_PYTHON",executable)
    pad(JOY_BUTTON_B)
    desk.hover(a,true)
    pad(JOY_BUTTON_A)
    check(desk.card.get("word")=="The","short A still defines")
    pad(JOY_BUTTON_B)
    desk.hover(a,true)
    button(JOY_BUTTON_A,true)
    view.tick(.5)
    desk.hover(point_at("sight"),true)
    view.tick(.01)
    await show_view("drag")
    button(JOY_BUTTON_A,false)
    check(view.active and view.source.ends_with("sight"),"held A extends across lines")
    pad(JOY_BUTTON_B)
    check(view.engine.pid<0,"dismissal cancels pending work")
    desk.hover(b,true)
    button(JOY_BUTTON_A,true)
    pad(JOY_BUTTON_Y)
    button(JOY_BUTTON_A,false)
    check(view.full and view.source==sentences[0],"Y selects full paragraph")
    await complete()
    await show_view("parallel")
    var previous:int=r.prefs.split
    pad(JOY_BUTTON_DPAD_RIGHT)
    check(r.prefs.split==previous+1,"resize columns")
    pad(JOY_BUTTON_LEFT_STICK)
    pad(JOY_BUTTON_LEFT_STICK)
    seat.navigation.advance(.3)
    pad(JOY_BUTTON_DPAD_RIGHT)
    check(r.prefs.english==3 and r.prefs.chinese==5,"independent type sizes")
    pad(JOY_BUTTON_RIGHT_SHOULDER)
    check(view.source==sentences[1] and r.offset==blocks[1].start,"RB advances both columns")
    await complete()
    check("两点半" in view.engine.result,"Chinese time expression")
    pad(JOY_BUTTON_Y)
    await show_view("black")
    pad(JOY_BUTTON_LEFT_SHOULDER)
    check(view.engine.cached and view.source==sentences[0],"LB returns from memory")
    pad(JOY_BUTTON_B)
    click(a,true,true)
    click(a+Vector2(-99,0),false,true)
    check(not view.active and not desk.modal(),"quick swipe avoids translation")
    r.act("ok")
    r.index=r.TOOLS.find("parallel")
    r.act("ok")
    check(view.active and view.full,"reading menu opens dual view")
    view.close()
    r.mode="page"
    view.selection(0,blocks[1].start+7)
    check("\nAt half" in view.source,"multi-paragraph selection")
    view.close()
    r.jump(0,blocks[2].start)
    desk.open_notes()
    pad(JOY_BUTTON_A)
    check("村" in desk.card.get("body",""),"reopen bilingual note")
    pad(JOY_BUTTON_A)
    check(r.offset==0 and not desk.modal(),"return to saved passage")
    view.open_paragraph(blocks[2].start)
    view.advance(1)
    check(view.notice=="End of book" and r.offset==blocks[2].start,"end of book stays put")
    view.close()
    for voice in seat.sound.voices:voice.stop()
    seat.sound.action.stop()
    await create_timer(.25).timeout
    seat.free()
    await process_frame
    print("PARALLEL TEST errors=",errors)
    quit(1 if errors else 0)
