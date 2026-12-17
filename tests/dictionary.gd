extends SceneTree
## Exercise the actual page, shaped line bounds, controls and local notebook.
var errors:=0
var seat
var r
var desk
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

func fixture(text:String,lang:String) -> void:
    var block={"text":text,"start":0,"heading":false,"marks":[]}
    r.book={"id":"test-"+lang,"title":"Lights on the water","language":lang,"sections":[{"blocks":[block],"length":text.length()+1,"chunks":[0],"title":"02:37"}]}
    r.echo_left=0.
    r.prefs.dictionary=0
    r.mode="page"
    r.help_time=0.
    r.jump(0)
    desk.reset()

func pad(id:int) -> void:
    var e:=InputEventJoypadButton.new()
    e.button_index=id
    e.device=4
    e.pressed=true
    seat._input(e)
    e.pressed=false
    seat._input(e)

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
    desk=r.words
    r.set_process(false)
    r.save_path="user://dictionary-test-%d.json"%OS.get_process_id()
    desk.saved=[]
    var lex=desk.lex
    lex.use(1)
    for pair in [["incandescent","heated"],["children","child"],["cities","city"],["walking","walk"],["disappeared","disappear"],["forgotten","forget"]]:
        check(pair[1] in lex.meaning(pair[0]),pair[0])
    lex.use(2)
    for pair in [["habíamos","haber"],["pudieron","poder"],["desaparecieron","desaparecer"],["tuviese","tener"],["caminando","caminar"],["casa","vivienda"]]:
        check(pair[1] in lex.meaning(pair[0]),pair[0])
    lex.use(3)
    check("chéng shì" in lex.meaning("城市") and "city" in lex.meaning("城市"),"Chinese tones")
    check("train" in lex.meaning("火車") and "train" in lex.meaning("火车"),"traditional and simplified")
    fixture("A quiet journey begins. The distant lights disappeared beneath a layer of incandescent mist. A passenger turned the page. The lights of the harbour softened in the rain.","en")
    var at:=point_at("incandescent")
    desk.hover(at,true)
    check(desk.selected.get("word")=="incandescent","wrapped text controller selection")
    pad(JOY_BUTTON_A)
    check("heated" in desk.card.get("body",""),"A opens definition")
    await show_view("english")
    if DisplayServer.get_name()!="headless":check(not desk.panel.intersects(desk.selected.rects[0]),"card clears selected word")
    pad(JOY_BUTTON_X)
    desk.load_notes()
    check(desk.saved.size()==1 and "mist" in desk.saved[0].context,"saved passage after reload")
    desk.open_notes()
    pad(JOY_BUTTON_A)
    await show_view("notes")
    pad(JOY_BUTTON_A)
    check(r.offset>0 and not desk.modal(),"jump to saved passage")
    desk.open_notes()
    pad(JOY_BUTTON_A)
    pad(JOY_BUTTON_X)
    desk.load_notes()
    check(desk.saved.is_empty(),"notebook removal survives reload")
    fixture("Cuando llegamos al río, las últimas luces desaparecieron entre las nubes. Habíamos esperado toda la noche.","es-MX")
    r.prefs.side=0
    r.prefs.paper=r.OLED
    r.reflow()
    at=point_at("desaparecieron")
    var motion:=InputEventMouseMotion.new()
    motion.position=at
    seat._input(motion)
    check(desk.selected.get("word")=="desaparecieron" and not desk.modal(),"hover underlines without opening")
    var e:=InputEventMouseButton.new()
    e.position=at
    e.pressed=true
    e.button_index=MOUSE_BUTTON_LEFT
    seat._input(e)
    e.pressed=false
    seat._input(e)
    check("desaparecer" in desk.card.get("body",""),"mouse lookup in Spanish")
    await show_view("spanish")
    r.echo_left=0.
    fixture("他坐在窗边，看着远处的城市。雨水沿着玻璃慢慢滑落。火车穿过一座桥，河面上的灯光轻轻摇晃。","zh-Hans")
    r.prefs.paper=r.CLEAR
    r.prefs.blur=1
    r.prefs.size=5
    r.prefs.width=0
    r.reflow()
    at=point_at("市")
    var tap:=InputEventScreenTouch.new()
    tap.position=at
    tap.pressed=true
    seat._input(tap)
    tap.pressed=false
    seat._input(tap)
    check(desk.card.get("word")=="城市","touch selects compound from second character")
    await show_view("chinese")
    pad(JOY_BUTTON_DPAD_RIGHT)
    check(desk.card.get("word")=="市","select individual character")
    pad(JOY_BUTTON_B)
    check(not desk.modal() and r.mode=="page","return to page")
    var axis:=InputEventJoypadMotion.new()
    axis.device=4
    axis.axis=JOY_AXIS_LEFT_X
    axis.axis_value=.7
    seat._input(axis)
    check(desk.pad_device==4,"left stick routed to dictionary")
    desk.move_cursor(Vector2.ONE,.04)
    check(desk.pad,"left stick activates cursor")
    desk.tick(6.)
    check(not desk.pad,"timeout")
    r.prefs.dictionary=4
    desk.hover(at)
    check(desk.selected.is_empty(),"dictionary off")
    r.go("options")
    r.index=10
    await show_view("tools")
    for voice in seat.sound.voices:voice.stop()
    seat.sound.action.stop()
    await create_timer(.25).timeout
    seat.free()
    await process_frame
    print("DICTIONARY TEST errors=",errors)
    quit(1 if errors else 0)
