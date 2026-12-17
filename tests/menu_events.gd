extends SceneTree
# Smoke test through Godot's input queue and viewport, independent of the
# direct _input sequences in the larger in-game check. No live preferences.
var seat
var failures:=0

func _initialize() -> void:
    call_deferred("run")

func emit(event:InputEvent) -> void:
    Input.parse_input_event(event.duplicate())
    Input.flush_buffered_events()

func button(code:JoyButton,device:int=0) -> void:
    for down in [true,false]:
        var event:=InputEventJoypadButton.new()
        event.device=device
        event.button_index=code
        event.pressed=down
        emit(event)

func key(code:Key,shift:bool=false) -> void:
    for down in [true,false]:
        var event:=InputEventKey.new()
        event.keycode=code
        event.shift_pressed=shift
        event.pressed=down
        emit(event)

func check_page(page:String,description:String) -> void:
    if seat.panel.page==page:print("PASS ",description)
    else:
        failures+=1
        push_error("FAIL "+description+" • current page "+seat.panel.page)

func run() -> void:
    seat=load("res://night.tscn").instantiate()
    seat.test_mode=true
    root.add_child(seat)
    await process_frame
    button(JOY_BUTTON_START)
    await process_frame
    key(KEY_ESCAPE)
    await create_timer(.4).timeout
    check_page("panel","Start and Esc on adjacent frames leave the menu visible")
    button(JOY_BUTTON_RIGHT_SHOULDER)
    for i in 8:
        await create_timer(.11).timeout
        button(JOY_BUTTON_DPAD_DOWN)
    button(JOY_BUTTON_A)
    button(JOY_BUTTON_A,1)
    await create_timer(.4).timeout
    check_page("ticket","one confirmation through two pad IDs opens the ticket")
    button(JOY_BUTTON_B)
    key(KEY_ESCAPE)
    await create_timer(.4).timeout
    check_page("panel","one Back through two input paths keeps the parent page")
    button(JOY_BUTTON_B)
    check_page("","intentional second Back returns to the cabin")
    seat.set_process(false)
    navigation_checks()
    seat.set_process(true)
    seat.command("quit")
    if failures:quit(1)

func expect(ok:bool,description:String) -> void:
    if ok:print("PASS ",description)
    else:
        failures+=1
        push_error("FAIL "+description)

func navigation_checks() -> void:
    var ui=seat.panel
    ui.tab=0
    ui.open("panel")
    for i in 3:seat._process(.1)
    button(JOY_BUTTON_RIGHT_SHOULDER)
    button(JOY_BUTTON_RIGHT_SHOULDER,1)
    expect(ui.tab==1,"two RB device IDs move one tab")
    ui.tab=1
    button(JOY_BUTTON_LEFT_SHOULDER)
    key(KEY_TAB,true)
    expect(ui.tab==0,"LB and Shift+Tab move one tab")
    ui.tab=0
    button(JOY_BUTTON_DPAD_DOWN)
    key(KEY_DOWN)
    button(JOY_BUTTON_DPAD_DOWN,1)
    expect(ui.selected==1,"D-pad, arrow and mirrored pad move one row")
    ui.selected=1
    key(KEY_UP)
    button(JOY_BUTTON_DPAD_UP)
    expect(ui.selected==0,"keyboard before D-pad moves one row")
    ui.selected=5
    seat.settings.level=.5
    key(KEY_RIGHT)
    key(KEY_RIGHT)
    expect(is_equal_approx(seat.settings.level,.55),"a bouncing arrow key changes the slider once")
    seat._process(.1)
    seat._process(.05)
    key(KEY_RIGHT)
    expect(is_equal_approx(seat.settings.level,.60),"the next deliberate arrow press still works")
    ui.tab=0
    for i in 6:
        seat._process(.1)
        seat._process(.03)
        button(JOY_BUTTON_RIGHT_SHOULDER)
        key(KEY_TAB)
        expect(ui.tab==(i+1)%6,"single tab step to "+ui.TABS[(i+1)%6])
    var reverse_ok:=true
    for i in 6:
        seat._process(.1)
        seat._process(.04)
        key(KEY_TAB,true)
        button(JOY_BUTTON_LEFT_SHOULDER)
        if ui.tab!=5-i:reverse_ok=false
    expect(reverse_ok,"reach every tab in reverse with keyboard first")
    var count:int=ui.rows().size()
    var all_rows:bool=count==11 and ui.rows()[-1]=="weather"
    for i in count:
        seat._process(.1)
        seat._process(.03)
        button(JOY_BUTTON_DPAD_DOWN)
        button(JOY_BUTTON_DPAD_DOWN,1)
        key(KEY_DOWN)
        if ui.selected!=(i+1)%count:all_rows=false
    expect(all_rows,"every seat row including weather reachable with simultaneous pad and arrow reports")
    var held_lb:=InputEventJoypadButton.new()
    held_lb.button_index=JOY_BUTTON_LEFT_SHOULDER
    held_lb.pressed=true
    emit(held_lb)
    for i in 8:seat._process(.1)
    emit(held_lb)
    button(JOY_BUTTON_LEFT_SHOULDER,1)
    expect(ui.tab==5,"a held LB never scrolls through tabs")
    held_lb.pressed=false
    emit(held_lb)
    button(JOY_BUTTON_RIGHT_SHOULDER)
    seat._process(.1)
    button(JOY_BUTTON_RIGHT_SHOULDER,1)
    expect(ui.tab==0,"a delayed second RB device still moves only one tab")
    var pad_down:=InputEventJoypadButton.new()
    pad_down.button_index=JOY_BUTTON_DPAD_DOWN
    pad_down.pressed=true
    var arrow:=InputEventKey.new()
    arrow.keycode=KEY_DOWN
    arrow.pressed=true
    emit(pad_down)
    emit(arrow)
    arrow.echo=true
    emit(arrow)
    for i in 4:seat._process(.1)
    expect(ui.selected==1,"a short hold and OS auto-repeat stay on the first row change")
    seat._process(.06)
    expect(ui.selected==2,"a held direction repeats on only one clock")
    pad_down.pressed=false
    arrow.echo=false
    arrow.pressed=false
    emit(arrow)
    emit(pad_down)
    for i in 6:seat._process(.1)
    expect(ui.selected==2,"release stops all directional repeats")
    arrow.pressed=true
    emit(arrow)
    seat._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
    for i in 6:seat._process(.1)
    expect(ui.selected==3,"lost focus clears a held keyboard arrow")
    arrow.pressed=false
    emit(arrow)
    ui.tab=2
    ui.selected=1
    var before:int=seat.settings.band
    key(KEY_LEFT)
    button(JOY_BUTTON_DPAD_LEFT)
    expect(seat.settings.band==posmod(before-1,seat.sound.BANDS.size()),"mirrored station adjustment tunes only once")
    ui.selected=ui.rows().find("shuffle")
    button(JOY_BUTTON_A)
    button(JOY_BUTTON_A,1)
    key(KEY_ENTER)
    expect(seat.settings.shuffle and ui.current()=="shuffle","one shuffle toggle with two pad IDs and mirrored Enter")
    for i in 4:seat._process(.1)
    button(JOY_BUTTON_A)
    expect(not seat.settings.shuffle,"a deliberate second press turns shuffle off")
    ui.open("")
    seat.command("volume")
    expect(ui.current()=="music","physical volume shortcut reaches the music slider")
    ui.open("")
