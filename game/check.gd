extends Node
# No live save access. Input events traverse the same paths as the game.
var seat
var failed:=0
var screen:=false
var dir:=OS.get_environment("NIGHT_CAPTURES")

func check(condition:bool,title:String) -> void:
    if not condition:
        failed+=1
        push_error("FAIL "+title)
    else:print("PASS ",title)

func step(count:int) -> void:
    for i in count:seat._process(.1)

func key(code:Key) -> void:
    if code in seat.navigation.KEYS:seat.navigation.advance(.12)
    var ev:=InputEventKey.new()
    ev.keycode=code
    ev.pressed=true
    seat._input(ev)
    ev.pressed=false
    seat._input(ev)

func pad(button:JoyButton,device:int=0) -> void:
    # These tap sequences represent deliberate presses. The queue test also
    # submits raw duplicate packets without advancing time.
    if button in seat.navigation.PAD:seat.navigation.advance(.12)
    var ev:=InputEventJoypadButton.new()
    ev.button_index=button
    ev.device=device
    ev.pressed=true
    seat._input(ev)
    ev.pressed=false
    seat._input(ev)

func axis(id:JoyAxis,value:float) -> void:
    var event:=InputEventJoypadMotion.new()
    event.device=4
    event.axis=id
    event.axis_value=value
    Input.parse_input_event(event)
    Input.flush_buffered_events()

func tune_settle() -> void:
    # Native loads use a worker; frame stepping alone is not a clock.
    for i in 120:
        if seat.sound.track==seat.sound.wanted:break
        await get_tree().process_frame
        seat._process(.1)

func tap(pos:Vector2) -> void:
    var ev:=InputEventScreenTouch.new()
    ev.device=0
    ev.position=pos
    ev.pressed=true
    seat._input(ev)
    ev.pressed=false
    seat._input(ev)

func shot(id:String) -> void:
    if screen:
        await RenderingServer.frame_post_draw
        await RenderingServer.frame_post_draw
        if dir!="":
            var img:=get_viewport().get_texture().get_image()
            check(img.save_png(dir+"/"+id+".png")==OK,"picture "+id)
    else:await get_tree().process_frame

func benchmark_checks() -> void:
    var ui=seat.panel
    var study=seat.benchmark
    var route=seat.cabin.route
    var saved:float=route.distance_m
    var anchor:int=seat.reader.offset
    var prefs:Dictionary=seat.settings.duplicate(true)
    var frame_stats=study.stats(PackedInt64Array([10000,25000,25000,27000,32000,41000]),40)
    var jitter=study.stats(PackedInt64Array([16665,16667,16697,16800,17000,25000,25001,50100]),60)
    check(jitter.missed==7 and jitter.late==2 and jitter.stalls==1,"limiter jitter distinguished from late frames and stalls")
    check(frame_stats.median==26. and frame_stats.p99==41. and frame_stats.missed==3,"percentiles and strict frame budget")
    pad(JOY_BUTTON_DPAD_UP)
    check(ui.current()=="benchmark","benchmark reachable by controller in Picture")
    await shot("benchmark-menu")
    pad(JOY_BUTTON_A)
    check(study.active and not ui.visible and study.page.book.title=="The Light Above the Bakery","benchmark loads only the internal sample")
    if not study.active:
        ui.selected=0
        return
    var start:int=study.start_us
    study.tick(start+1000000)
    check(study.samples.is_empty(),"warm-up frames excluded")
    pad(JOY_BUTTON_B)
    key(KEY_ESCAPE)
    check(not study.active and ui.visible and ui.from_book and ui.page=="panel","B cancels timing once even with mirrored Escape")
    await get_tree().process_frame
    pad(JOY_BUTTON_A)
    if not study.active:
        check(false,"benchmark restarts")
        ui.selected=0
        return
    for i in 4:
        start=study.start_us
        study.tick(start+1500000)
        for j in range(1,5):study.tick(start+1500000+j*16000)
        if i==0:await shot("benchmark-street")
        if i==2:check(study.scene.route.region==6 and not study.scene.route.platform.visible,"benchmark clears station geometry before coast")
        if i==3:
            check(study.page.text_only() and seat.grade.get_shader_parameter("reading_blur")==7.,"benchmark runs transparent EPUB through live blur")
            await shot("benchmark-book")
        study.tick(start+7500000)
    check(study.done and study.results.size()==5 and study.results[-1].n==20 and study.results[-1].missed==4,"four recorded scenes and combined frame intervals on a synthetic clock")
    check(study.summary.contains("Reading") and study.summary.contains("median ms") and not study.summary.contains(seat.reader.root_dir),"shareable results omit private shelf paths")
    await shot("benchmark-results")
    key(KEY_ESCAPE)
    check(not study.active and seat.world.get_camera_3d()==seat.camera and seat.cabin.visible and not seat.grade.get_shader_parameter("reading_blur"),"benchmark restores camera and clears local blur")
    check(seat.settings==prefs and route.distance_m==saved and anchor==seat.reader.offset and ui.from_book,"benchmark preserves route, reading position and preferences")
    var cap:=Engine.max_fps
    var sync:=DisplayServer.window_get_vsync_mode() if screen else DisplayServer.VSYNC_ENABLED
    seat.menu_echo_left=0.
    pad(JOY_BUTTON_DPAD_UP)
    check(ui.current()=="test_run","route selection directly above benchmark")
    for i in 4:pad(JOY_BUTTON_DPAD_LEFT)
    check(seat.settings.test_run==3,"controller selects uncapped crossing test")
    var preset:int=seat.settings.quality
    seat.settings.quality=4
    seat.apply_picture()
    check(seat.world.msaa_3d==Viewport.MSAA_4X and seat.cabin.tuner.get_shader_parameter("ultra") and seat.cabin.water.get_shader_parameter("tier")==4,"Ultra enables fine surfaces and refraction")
    pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_A)
    check(study.active and study.crossing and Engine.max_fps==0,"uncapped test removes application cap")
    if study.active:
        check(study.scene.route.flyover.visible and study.scene.route.tier==4,"crossing starts with traffic at the selected quality")
        for i in 4:
            start=study.start_us
            study.tick(start+1500000)
            for j in range(1,241):study.tick(start+1500000+25000*j)
            if i==1:
                check(study.scene.route.region==9,"river stage uses the new span")
                await shot("benchmark-river")
        check(study.done and Engine.max_fps==cap and study.results[-1].late==0,"uncapped completion restores cap and handles exact threshold")
        check(study.comparison=="","uncapped crossing excludes the earlier reference route")
        check(not screen or DisplayServer.window_get_vsync_mode()==sync,"V-Sync setting restored on completion")
        pad(JOY_BUTTON_B)
        await get_tree().process_frame
        pad(JOY_BUTTON_A)
        pad(JOY_BUTTON_B)
        check(not study.active and Engine.max_fps==cap,"uncapped cancellation restores cap")
        await get_tree().process_frame
        seat.settings.quality=3
        seat.apply_picture()
        study.start()
        for i in 4:
            start=study.start_us
            study.tick(start+1500000)
            study.tick(start+7500000)
        check(study.done and study.comparison.begins_with("Ultra") and "Previous run" in study.summary and "Desktop" in study.summary,"changing only graphics quality compares against the previous completed run")
        study.close()
        await get_tree().process_frame
    for mode in [4,5,6]:
        seat.settings.test_run=mode
        study.start()
        check(study.active and study.weather_run and study.count==5 and study.uncapped==(mode==5) and study.duration_us==(360000000 if mode==6 else 7500000),"five weather views, duration and cap for route %d"%mode)
        for i in 5:
            start=study.start_us
            study.tick(start+1500000)
            study.tick(start+4500000)
            if mode==4:await shot("rain-route-%d"%i)
            study.tick(start+study.duration_us)
        check(study.done and study.results.size()==6 and study.summary.contains("Clearing") and Engine.max_fps==cap,"weather route %d completes and restores cap on synthetic clock"%mode)
        study.close()
        await get_tree().process_frame
    seat.settings.quality=preset
    seat.apply_picture()
    check(seat.cabin.route.tier==preset and not seat.cabin.tuner.get_shader_parameter("ultra"),"return to normal shading after Ultra")
    seat.settings.test_run=0
    pad(JOY_BUTTON_DPAD_DOWN)
    seat.menu_echo_left=0.

func run(main) -> void:
    seat=main
    seat.set_process(false)
    screen=DisplayServer.get_name()!="headless"
    seat.panel.hints=0.
    seat.entrance=1.
    seat.cabin.clock=4.5
    seat._process(.016)
    await get_tree().process_frame
    await shot("window")
    if screen and (OS.has_feature("linux") or OS.has_feature("windows")) and DisplayServer.screen_get_size()==Vector2i(1280,800) and not OS.get_cmdline_args().has("--windowed"):
        check(get_window().size==Vector2i(1280,800) and seat.world.size==Vector2i(1152,720),"native handheld size with 90% scene")
    var route=seat.cabin.route
    check(seat.cabin.layers.size()==3 and seat.cabin.poles.size()==3 and route.blocks.size()==8,"fixed scenery pools")
    var streams=seat.cabin.streams
    check(streams.state.get_width()==64 and streams.texture.get_width()==64,"bounded water state bound to the pane")
    var playing:=true
    for i in 4:playing=playing and seat.sound.voices[i].playing
    check(playing and seat.sound.voices.size()==12,"receiver, wheels, rain and carriage")
    check(seat.sound.voices[4].stream_paused and seat.sound.voices[5].stream_paused,"idle passing and tuning decoders paused")
    tap(seat.project(Vector3(-.535,1.31,.303)))
    check(not seat.settings.lamp,"touch lamp")
    step(6)
    check(seat.lamp==0.,"lamp transition")
    await shot("unlit")
    key(KEY_L)
    pad(JOY_BUTTON_LEFT_SHOULDER)
    step(19)
    var rain_steps:int=streams.steps
    step(1)
    check(seat.curtain==1.,"gamepad curtains")
    check(not seat.cabin.route.visible and not seat.cabin.objects.Pane.visible,"skip exterior rendering behind closed curtains")
    check(streams.steps==rain_steps,"closed curtains pause the moving water")
    await shot("closed")
    tap(seat.project(Vector3(.03,1.2,.15)))
    check(not seat.settings.curtain,"reopen drapes")
    tap(seat.project(Vector3(.28,.94,.397)))
    check(not seat.settings.radio,"receiver hit")
    key(KEY_G)
    check(seat.settings.rain==1.,"weather cycle")
    step(20)
    check(seat.cabin.route.visible and seat.cabin.objects.Pane.visible,"resume exterior when open")
    check(streams.steps>rain_steps and streams.merges>0,"reopening the curtains resumes collecting rain")
    check(seat.sound.levels.x<.001,"smooth mute")
    pad(JOY_BUTTON_X)
    pad(JOY_BUTTON_DPAD_RIGHT)
    step(11)
    await tune_settle()
    check(seat.sound.track==3 and seat.settings.band==1,"tune to 102.5")
    seat.aim=Vector2(-15.,-18.)
    seat.zoom=14.
    step(12)
    await shot("receiver")
    pad(JOY_BUTTON_B)
    step(16)
    tap(seat.project(Vector3(-.059,.773,.628)))
    check(seat.panel.page=="ticket","inspect ticket")
    await shot("ticket")
    pad(JOY_BUTTON_B)
    pad(JOY_BUTTON_START)
    check(seat.panel.page=="panel","open controls")
    for i in 5:pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_DPAD_LEFT)
    check(is_equal_approx(seat.settings.level,.72),"adjust lamp")
    for i in 2:pad(JOY_BUTTON_DPAD_DOWN)
    for i in 8:pad(JOY_BUTTON_DPAD_RIGHT)
    step(17)
    check(is_equal_approx(seat.curtain,.4),"partial curtains")
    await shot("panel")
    seat.adjust("draw",0.)
    for i in 2:pad(JOY_BUTTON_RIGHT_SHOULDER)
    for i in 2:pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_DPAD_RIGHT)
    step(10)
    await tune_settle()
    check(seat.sound.track==4,"next recording")
    pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_A)
    check(seat.settings.stars==16,"favourite")
    await shot("radio")
    check(not seat.settings.shuffle and seat.sound.shuffle==null,"shuffle defaults off")
    for i in 3:pad(JOY_BUTTON_DPAD_DOWN)
    var stream=seat.sound.voices[0].stream
    pad(JOY_BUTTON_A)
    check(seat.panel.current()=="shuffle" and seat.settings.shuffle and seat.panel.value("shuffle")=="On","toggle shuffle on Radio with A")
    check(seat.sound.voices[0].stream==stream and seat.sound.wanted==4 and seat.sound.track==4,"shuffle leaves the playing song alone")
    await shot("shuffle")
    if screen:
        step(3)
        for i in 4:pad(JOY_BUTTON_DPAD_UP)
        pad(JOY_BUTTON_A)
        check(seat.panel.page=="library" and seat.settings.shuffle,"browse the library without leaving shuffle")
        await shot("shuffle-library")
        pad(JOY_BUTTON_B)
        for i in 4:pad(JOY_BUTTON_DPAD_DOWN)
    key(KEY_LEFT)
    check(not seat.settings.shuffle and seat.panel.value("shuffle")=="Off","left arrow restores normal order")
    key(KEY_RIGHT)
    step(3)
    tap(seat.panel.origin()+Vector2(418.,seat.panel.TOP+seat.panel.row_height()*6.5))
    check(not seat.settings.shuffle and seat.sound.shuffle==null,"tap shuffle off")
    tap(seat.panel.origin()+Vector2(312.,seat.panel.TOP+seat.panel.row_height()*8.5))
    check(is_equal_approx(seat.settings.rails,.5),"touch slider")
    pad(JOY_BUTTON_RIGHT_SHOULDER)
    pad(JOY_BUTTON_DPAD_LEFT)
    check(seat.settings.quality==0,"battery graphics")
    pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_DPAD_LEFT)
    check(Engine.max_fps==40,"40 fps cap flag")
    rain_steps=streams.steps
    step(1)
    check(seat.cabin.route.tier==0 and streams.steps==rain_steps,"battery uses procedural rain only")
    await shot("picture")
    pad(JOY_BUTTON_B)
    await shot("battery")
    seat.cycle("quality",1)
    seat.cycle("quality",1)
    step(3)
    await shot("detail")
    seat.cycle("quality",1)
    step(3)
    check(seat.world.msaa_3d==Viewport.MSAA_4X,"desktop anti-aliasing")
    await shot("desktop")
    seat.cycle("quality",-1)
    seat.cycle("quality",-1)
    check(seat.filtered(Vector2(.14,0))==Vector2.ZERO and seat.filtered(Vector2.RIGHT)==Vector2.RIGHT,"dead zone and full deflection")
    axis(JOY_AXIS_RIGHT_X,.74)
    axis(JOY_AXIS_TRIGGER_RIGHT,.92)
    step(5)
    check(seat.aim.x<seat.HOME.x-2. and seat.zoom>4., "Godot joystick input and trigger zoom")
    axis(JOY_AXIS_RIGHT_X,0.)
    axis(JOY_AXIS_TRIGGER_RIGHT,0.)
    pad(JOY_BUTTON_B)
    seat.joy_connection(75,true)
    seat.joy_connection(75,false)
    check(seat.pad_id!=75,"pad disconnect")
    seat.joy_connection(75,true)
    check(seat.pad_id==75,"pad reconnect")
    var path:="user://check-%d.cfg"%OS.get_process_id()
    check(seat.write_settings(path),"save preferences")
    seat.settings.stars=0
    seat.read_settings(path)
    check(seat.settings.stars==16 and seat.settings.limit==1,"restore favourites and cap")
    check(seat.write_settings(path),"replace preferences")
    seat.settings.home=1
    seat.settings.stars=16385
    seat.settings.tone=3
    seat.settings.track=14
    seat.settings.clock_delta=90
    check(seat.write_settings(path),"store new preferences")
    seat.settings.home=0
    seat.settings.stars=0
    seat.read_settings(path)
    check(seat.settings.stars==16385 and seat.settings.home==1 and seat.settings.tone==3 and seat.settings.track==14 and seat.settings.band==2 and seat.settings.clock_delta==90,"restore new favourites, starting bed, clock and tone")
    seat.settings.home=0
    seat.settings.tone=0
    seat.settings.track=4
    seat.settings.band=1
    seat.settings.clock_delta=0
    seat.settings.stars=16
    DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
    pad(JOY_BUTTON_START)
    for i in 2:pad(JOY_BUTTON_RIGHT_SHOULDER)
    pad(JOY_BUTTON_DPAD_RIGHT)
    pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_A)
    step(18)
    check(seat.asleep and seat.world.render_target_update_mode==SubViewport.UPDATE_DISABLED and seat.sleep_clock>890.,"sleep disables 3D")
    rain_steps=streams.steps
    step(1)
    check(streams.steps==rain_steps,"no water uploads in sleep")
    await shot("sleep")
    seat.sleep_clock=.45
    step(21)
    check(seat.sound.levels.length()<.001 and seat.sound.voices[0].stream_paused,"sleep timer silence")
    pad(JOY_BUTTON_B)
    step(24)
    check(not seat.asleep and seat.sound.levels.length()>.01,"wake with B")
    pad(JOY_BUTTON_A)
    check(seat.cabin.wiped==1.,"wipe centred window with A")
    pad(JOY_BUTTON_RIGHT_SHOULDER)
    check(seat.settings.rain==0.,"controller rainfall")
    seat.adjust("rain",.77)
    pad(JOY_BUTTON_START)
    for i in 2:pad(JOY_BUTTON_RIGHT_SHOULDER)
    for i in 3:pad(JOY_BUTTON_DPAD_UP)
    var read_all:=true
    for doc in ["ticket","paper","guide","card","pages"]:
        pad(JOY_BUTTON_DPAD_DOWN)
        pad(JOY_BUTTON_A)
        read_all=read_all and seat.panel.page==doc
        if doc=="pages":await shot("pages")
        pad(JOY_BUTTON_B)
        pad(JOY_BUTTON_DPAD_UP)
        pad(JOY_BUTTON_DPAD_RIGHT)
    check(read_all and seat.panel.page=="panel","controller reads all five items and returns")
    for i in 2:pad(JOY_BUTTON_LEFT_SHOULDER)
    for i in 2:pad(JOY_BUTTON_DPAD_UP)
    pad(JOY_BUTTON_A)
    step(18)
    check(seat.chair>.97,"recline with controller")
    pad(JOY_BUTTON_A)
    pad(JOY_BUTTON_RIGHT_SHOULDER)
    pad(JOY_BUTTON_B)
    step(24)
    key(KEY_H)
    check(not seat.settings.hints and seat.panel.page=="","clear view")
    seat.cabin.wiped=0.
    for pair in [["homes",108.],["passing",184.],["works",920.],["tunnel",1348.],["fields",6705.],["river",8065.],["bridge",8215.],["city",9520.]]:
        route.distance_m=pair[1]
        route.plate_phase=.27 if pair[0]=="fields" else .767
        if pair[0] in ["fields","river","bridge"]:route.road_height=0.
        seat._process(.016)
        await shot(pair[0])
    seat.cycle("tone",1)
    seat._process(.016)
    await shot("dim")
    seat.cycle("tone",1)
    seat._process(.016)
    await shot("standard")
    seat.cycle("tone",1)
    seat._process(.016)
    await shot("blackroom")
    seat.cycle("tone",1)
    seat._process(.016)
    await shot("cinema")
    seat.command("grain")
    check(seat.grade.get_shader_parameter("grain") and seat.grade.get_shader_parameter("cinema"),"Midnight Cinema and optional grain")
    seat.command("grain")
    seat.cycle("tone",1)
    pad(JOY_BUTTON_LEFT_STICK)
    step(28)
    check(seat.rider.place==1 and seat.camera.position.y>1.5,"stand from seat")
    key(KEY_V)
    step(10)
    await shot("arrival")
    var touch:=InputEventScreenTouch.new()
    touch.index=2
    touch.device=0
    touch.position=seat.get_viewport().get_visible_rect().size*Vector2(.19,.78)
    touch.pressed=true
    seat._input(touch)
    var swipe:=InputEventScreenDrag.new()
    swipe.index=2
    swipe.device=0
    swipe.position=touch.position-Vector2(0.,96.)
    seat._input(swipe)
    print("Touch ",touch.position, " axis ", seat.rider.stick, " viewport ",seat.get_viewport().get_visible_rect().size)
    step(5)
    touch.pressed=false
    seat._input(touch)
    print("Foot position ",seat.rider.walk_position, " stick after release ",seat.rider.stick)
    check(seat.rider.walk_position.y<2.55 and seat.rider.stick==Vector2.ZERO,"touch walk and release")
    axis(JOY_AXIS_LEFT_Y,-1.)
    step(30)
    axis(JOY_AXIS_LEFT_Y,0.)
    check(is_equal_approx(seat.camera.position.z,1.412),"walk using left stick and stop at cushion")
    axis(JOY_AXIS_LEFT_X,1.)
    step(17)
    axis(JOY_AXIS_LEFT_X,0.)
    step(5)
    check(is_equal_approx(seat.camera.position.x,.348),"bed clearance")
    seat.aim=Vector2(-92.,-16.)
    step(20)
    var pan1:float=seat.sound.pan.pan
    seat.aim=Vector2(92.,-16.)
    step(20)
    check(pan1*seat.sound.pan.pan<-.1,"receiver follows listener heading")
    seat.aim=Vector2(179.,-11.)
    step(21)
    await shot("door")
    pad(JOY_BUTTON_A)
    step(18)
    check(seat.cabin.door>.98 and seat.sound.hall_level>.07,"slide door and hear corridor")
    key(KEY_V)
    step(15)
    await shot("ajar")
    pad(JOY_BUTTON_START)
    pad(JOY_BUTTON_RIGHT_SHOULDER)
    for i in 2:pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_A)
    step(18)
    check(seat.cabin.point().z>2.6,"bedside receiver")
    for i in 4:pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_DPAD_RIGHT)
    check(seat.settings.clock_delta==5,"move mechanical clock five minutes")
    await shot("room")
    pad(JOY_BUTTON_B)
    seat.rider.walk_position=Vector2(-.718,2.41)
    seat.aim=Vector2(-59.,-24.)
    key(KEY_V)
    step(20)
    await shot("bunk")
    key(KEY_V)
    key(KEY_O)
    pad(JOY_BUTTON_START)
    pad(JOY_BUTTON_LEFT_SHOULDER)
    for i in 2:pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_A)
    step(23)
    check(seat.rider.place==2 and seat.cabin.covers>.98 and seat.sound.private_mix<.85,"lie down and draw blanket")
    await shot("bed")
    seat.command("blanket")
    step(18)
    check(seat.cabin.covers==0.,"lower blanket")
    pad(JOY_BUTTON_B)
    step(18)
    check(seat.camera.position.is_equal_approx(seat.rider.SEAT_EYE),"one button return to seat")
    tap(seat.project(Vector3(-.495,.92,.602)))
    step(12)
    check(seat.cabin.objects.Pour.visible,"pour tea")
    await shot("tea")
    step(19)
    check(not seat.cabin.objects.Pour.visible,"return flask")
    seat.command("bedside")
    var old_tier:int=seat.settings.quality
    seat.settings.quality=5
    seat.apply_picture()
    check(route.tier==5 and seat.grade.get_shader_parameter("midnight"),"Midnight Ultra applies the OLED response")
    for place in ["Sleeping District","Inland Sea","Last Tram"]:
        seat.settings.route=route.REGIONS.find(place)+1
        route.set_region(seat.settings.route)
        step(92)
        check(route.region==seat.settings.route-1,"pin "+place)
        # Align the vehicle with the window for a repeatable reference.
        if route.region==12:route.events.tram=0.
        if route.region==11:route.events.ferry=0.
        seat._process(.016)
        await shot(place.to_lower().replace(" ","-"))
    var Weather=preload("res://world/weather.gd")
    seat.settings.weather=Weather.HEAVY
    route.weather.start(Weather.HEAVY,1.)
    route.events.tram=.06
    route.events.paint=1
    seat._process(.016)
    await shot("night-weather")
    for mode in [Weather.AFTER,Weather.CLEAR,Weather.FOG,Weather.SNOW]:
        seat.settings.weather=mode
        route.weather.start(mode,0.)
        seat._process(.016)
        await shot("weather-"+str(mode))
    seat.settings.weather=Weather.MANUAL
    route.weather.start(Weather.MANUAL,seat.settings.rain)
    seat.settings.quality=old_tier
    seat.apply_picture()
    for location in ["Forest","Coast","Mountains","Station"]:
        seat.settings.route=route.REGIONS.find(location)+1
        route.set_region(seat.settings.route)
        step(84)
        check(route.region==seat.settings.route-1,"pin "+location)
        check(route.platform.visible==(location=="Station"),"near platform visibility for "+location)
        await shot(location.to_lower())
    pad(JOY_BUTTON_START)
    for i in 4:pad(JOY_BUTTON_RIGHT_SHOULDER)
    await shot("oled")
    pad(JOY_BUTTON_DPAD_UP)
    pad(JOY_BUTTON_A)
    check(seat.panel.page=="calibrate","near black calibration")
    await shot("calibrate")
    pad(JOY_BUTTON_B)
    pad(JOY_BUTTON_B)
    key(KEY_F3)
    step(7)
    check(seat.panel.perf!="","diagnostic overlay")
    await shot("stats")
    key(KEY_F3)
    seat.command("controls")
    await shot("help")
    pad(JOY_BUTTON_B)
    await lounge_checks()
    if not screen:
        for track in [5,6,7,8,9,10,11,12,13,14,0,2,1]:
            seat.sound.request(track)
            await tune_settle()
            check(seat.sound.track==track, "bind "+seat.sound.TITLES[track])
        seat.sound.advance()
        await tune_settle()
        check(seat.sound.track==2,"advance within station")
        seat.cycle("playlist",1)
        var used:=[]
        for i in seat.sound.FILES.size():
            used.append(seat.sound.track)
            seat.sound.advance()
            await tune_settle()
        used.sort()
        check(used==range(66) and seat.sound.track==2,"overnight plays the full catalogue before repeating")
        route.set_region(0)
        route.metres=0.
        route.distance_m=0.
        print("Route order ",route.itinerary)
        var seen:={}
        for i in range(46):seen[str(route.itinerary.slice(i,i+5))]=1
        var regions:={}
        for region in route.itinerary:regions[region]=1
        check(seen.size()==46 and regions.size()==12,"no duplicate five-region sequence on a 36 km circuit")
        var initial:=get_tree().get_node_count()
        for i in 18000:seat.cabin.tick(.1)
        print("Thirty minute distance (m) ",route.distance_m)
        check(route.distance_m>16000. and route.distance_m<36000.,"30 minutes before one circuit")
        for i in 270000:seat.cabin.tick(.1)
        check(get_tree().get_node_count()==initial and route.distance_m<108000. and seat.cabin.pole_phase<42. and seat.cabin.phase.all(func(x):return x>=0. and x<1.),"8h simulated ride, bounded nodes and distances")
    menu_checks()
    if OS.get_environment("NIGHT_TEST_BOOKS")!="":await reading_checks()
    print("CHECK COMPLETE failures=",failed)
    seat.set_process(true)
    if failed:get_tree().quit(1)
    else:seat.command("quit")

func shuffle_checks(path:String) -> void:
    var sound=seat.sound
    seat.command("shuffle")
    seat.cycle("playlist",3)
    await tune_settle()
    check(sound.track==29 and sound.shuffle.order[0]==29,"keep current Moonlight selection")
    var order:Array=sound.shuffle.order.duplicate()
    var played:=[sound.track]
    for i in 5:
        sound.advance()
        await tune_settle()
        played.append(sound.track)
    check(played==order and played.all(func(id):return id in sound.MOONLIGHT),"Moonlight automatic shuffle follows the queue")
    sound.advance()
    await tune_settle()
    var next:int=sound.track
    check(next!=played[-1],"no repeat across shuffled rounds")
    seat.cycle("track",-1)
    await tune_settle()
    check(sound.track==played[-1],"previous crosses the shuffled boundary")
    seat.cycle("track",1)
    await tune_settle()
    check(sound.track==next,"next returns to the same shuffled song")
    seat.cycle("playlist",1)
    seat.cycle("band",1)
    await tune_settle()
    var band:int=seat.settings.band
    check(sound.shuffle.source==sound.CATALOG[band],"tuning restricts shuffle to the new station")
    seat.cycle("playlist",1)
    order=sound.shuffle.order.duplicate()
    seat.cycle("track",1)
    seat.cycle("track",1)
    check(sound.wanted==order[2] and seat.write_settings(path),"two rapid skips and save while tuning")
    await tune_settle()
    seat.command("shuffle")
    seat.read_settings(path)
    check(seat.settings.shuffle and sound.shuffle.order==order and sound.shuffle.cursor==2,"persist shuffle order and current recording")
    seat.cycle("track",1)
    await tune_settle()
    check(sound.track==order[3],"continue at next unheard song after reload")
    seat.select_track(order[-1])
    await tune_settle()
    check(sound.track==order[-1] and sound.shuffle.cursor==4 and sound.shuffle.order[5]==order[4],"library selection preserves unheard songs")
    seat.cycle("playlist",1)
    await tune_settle()
    check(sound.track in sound.LATE and sound.shuffle.source==sound.LATE,"Late Set restricts shuffle to nine songs")
    seat.select_track(29)
    await tune_settle()
    check(sound.playlist==0 and sound.shuffle.source==sound.CATALOG[2],"outside pick returns to shuffled station")
    seat.command("shuffle")
    seat.cycle("track",1)
    await tune_settle()
    check(sound.track==34 and not seat.settings.shuffle,"normal sequence resumes from the current song")
    seat.select_track(29)
    await tune_settle()
    DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func lounge_checks() -> void:
    var path:="user://library-check-%d.cfg"%OS.get_process_id()
    var legacy:=ConfigFile.new()
    legacy.set_value("seat","track",14)
    legacy.set_value("seat","stars",16385)
    legacy.set_value("seat","overnight",true)
    legacy.save(path)
    seat.read_settings(path)
    check(seat.settings.track==14 and seat.settings.stars==16385 and seat.settings.playlist==1,"Version 3 favourite IDs and playlist survive import")
    check(not seat.settings.shuffle and seat.sound.shuffle==null,"older saves retain the original running order")
    seat.settings.playlist=0
    seat.settings.route=5
    seat.cabin.route.set_region(5)
    seat.cabin.route.distance_m=2874.
    seat.cabin.route.metres=2874.
    seat.settings.ceiling=false
    seat.settings.draw=1.
    seat.settings.hints=false
    seat.panel.keyboard_help=false
    seat.panel.tab=0
    step(64)
    var before:float=seat.cabin.route.distance_m
    var current=seat.sound.voices[0].stream
    pad(JOY_BUTTON_START)
    pad(JOY_BUTTON_A)
    step(20)
    check(seat.cabin.in_lounge and seat.rider.place==3 and seat.cabin.lounge.visible and not seat.cabin.objects.Pane.visible and seat.cabin.route.visible,"controller opens lounge from a curtained sleeper")
    check(seat.cabin.route.distance_m>before and seat.sound.voices[0].stream==current and seat.sound.voices[0].playing,"same journey and receiver across the change")
    check(seat.sound.lounge_mix>.98 and seat.sound.hall_level>.04,"blend the wider lounge ambience")
    await shot("panorama")
    seat.command("tea")
    step(15)
    check(seat.cabin.lounge.cup_point().y>1.1,"lift the lounge cup")
    await shot("sip")
    step(20)
    check(seat.cabin.lounge.cup_point().is_equal_approx(seat.cabin.Lounge.CUP),"return cup to saucer")
    tap(seat.project(Vector3(.133,.79,.731)))
    check(seat.panel.page=="library","open liner notes with touch")
    var first_late:Vector2=(seat.panel.size-seat.panel.LIST)*.5+Vector2(94.,146.+5.5*seat.panel.CELL.y)
    tap(first_late)
    await tune_settle()
    check(seat.sound.track==15 and seat.settings.band==0,"touch plays Sodium Blue")
    pad(JOY_BUTTON_DPAD_RIGHT)
    pad(JOY_BUTTON_DPAD_RIGHT)
    for i in 2:pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_X)
    pad(JOY_BUTTON_A)
    await tune_settle()
    check(seat.sound.track==23 and seat.settings.stars==(16385 | (1<<23)),"controller plays and saves Half a Waltz")
    seat.settings.home=4
    seat.write_settings(path)
    seat.settings.home=0
    seat.settings.stars=0
    seat.read_settings(path)
    check(seat.settings.track==23 and seat.settings.band==2 and seat.settings.stars==(16385 | (1<<23)) and seat.settings.home==4,"original favourite bits and cafe home round-trip")
    DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
    await shot("library")
    pad(JOY_BUTTON_B)
    key(KEY_M)
    check(seat.panel.page=="library","keyboard opens library")
    tap(first_late+Vector2(seat.panel.CELL.x-120.,0.))
    check((seat.settings.stars & (1<<15))!=0 and seat.sound.track==23,"tap a star without changing the current tune")
    key(KEY_M)
    pad(JOY_BUTTON_START)
    for i in 2:pad(JOY_BUTTON_RIGHT_SHOULDER)
    for i in 2:pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_A)
    check(seat.panel.page=="library","radio page opens library")
    pad(JOY_BUTTON_B)
    for i in 3:pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_DPAD_LEFT)
    step(16)
    await tune_settle()
    check(seat.sound.playlist==6 and seat.sound.track==42,"Living Window opens the twelve new pieces")
    pad(JOY_BUTTON_DPAD_LEFT)
    step(16)
    await tune_settle()
    check(seat.sound.playlist==5 and seat.sound.track==36,"Crossing starts with the title track")
    pad(JOY_BUTTON_DPAD_LEFT)
    step(16)
    await tune_settle()
    check(seat.sound.playlist==4 and seat.sound.track==30,"Still Lit starts with Concrete Rain")
    pad(JOY_BUTTON_DPAD_LEFT)
    step(23)
    await tune_settle()
    check(seat.sound.playlist==3 and seat.sound.track==24,"Moonlight from controller")
    pad(JOY_BUTTON_DPAD_LEFT)
    step(27)
    await tune_settle()
    check(seat.sound.playlist==2 and seat.sound.track==15,"late set from controller")
    await shot("late")
    pad(JOY_BUTTON_B)
    if not screen:
        var ids:=[]
        for i in 9:
            ids.append(seat.sound.track)
            seat.sound.advance()
            await tune_settle()
        ids.sort()
        check(ids==range(15,24) and seat.sound.track==15,"nine new pieces before Late Set repeats")
    seat.cycle("playlist",1)
    await tune_settle()
    check(seat.sound.playlist==3 and seat.sound.track==24,"Moonlight starts with Arc Lamps")
    if not screen:
        var moon:=[]
        for i in 6:
            moon.append(seat.sound.track)
            seat.sound.advance()
            await tune_settle()
        moon.sort()
        check(moon==range(24,30) and seat.sound.track==24,"all six Moonlight tracks load before repeating")
    key(KEY_M)
    var last:Vector2=(seat.panel.size-seat.panel.LIST)*.5+Vector2(2.*seat.panel.CELL.x+94.,146.+9.5*seat.panel.CELL.y)
    tap(last)
    await tune_settle()
    check(seat.sound.track==29 and seat.settings.playlist==3,"touch Moonlight row to play Blue Porcelain")
    pad(JOY_BUTTON_X)
    seat.write_settings(path)
    seat.settings.stars=0
    seat.read_settings(path)
    check((seat.settings.stars & (1<<29))!=0 and seat.settings.playlist==3,"new favourite and playlist survive restart")
    DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
    pad(JOY_BUTTON_DPAD_DOWN)
    check(seat.panel.cursor_track()==34,"down from Moonlight reaches Coffee at 02:37")
    pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_X)
    seat.write_settings(path)
    seat.settings.stars=0
    seat.read_settings(path)
    check(seat.panel.cursor_track()==35 and (seat.settings.stars & (1<<35))!=0,"save and restore favourite above bit 31")
    DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
    pad(JOY_BUTTON_DPAD_DOWN)
    check(seat.panel.cursor_track()==40,"last pair in After Closing starts at Table for One")
    pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_X)
    seat.write_settings(path)
    seat.settings.stars=0
    seat.read_settings(path)
    check(seat.panel.cursor_track()==41 and (seat.settings.stars & (1<<41))!=0,"save and restore The Bakery Upstairs")
    DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
    pad(JOY_BUTTON_DPAD_DOWN)
    check(seat.panel.cursor_track()==46,"first new After Closing title")
    pad(JOY_BUTTON_DPAD_RIGHT)
    check(seat.panel.cursor_track()==53,"short Office Hours column clamps to Night Audit")
    pad(JOY_BUTTON_X)
    seat.write_settings(path)
    seat.settings.stars=0
    seat.read_settings(path)
    check((seat.settings.stars & (1<<53))!=0,"save favourite on fourth station")
    DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
    pad(JOY_BUTTON_DPAD_DOWN)
    check(seat.panel.cursor_track()==48,"wrap to Carbon Copy")
    pad(JOY_BUTTON_DPAD_LEFT)
    check(seat.panel.cursor_track()==6,"last row wraps to Velvet Hour")
    pad(JOY_BUTTON_B)
    seat.cycle("playlist",1)
    await tune_settle()
    if not screen:
        var fresh:=[]
        for i in 6:
            fresh.append(seat.sound.track)
            seat.sound.advance()
            await tune_settle()
        check(fresh==seat.sound.WINDOWS and seat.sound.track==30,"all six Still Lit tracks load in programme order")
    seat.cycle("playlist",1)
    await tune_settle()
    if not screen:
        var new_set:=[]
        for i in 6:
            new_set.append(seat.sound.track)
            seat.sound.advance()
            await tune_settle()
        check(new_set==seat.sound.CROSSING and seat.sound.track==36,"all six Crossing scores load and wrap")
    seat.cycle("playlist",1)
    seat.select_track(29)
    await tune_settle()
    check(seat.sound.playlist==0,"return to station mode")
    if not screen:await shuffle_checks(path)
    key(KEY_L)
    step(13)
    await shot("lounge_dim")
    key(KEY_L)
    seat.command("sleep")
    step(14)
    check(seat.world.render_target_update_mode==SubViewport.UPDATE_DISABLED and seat.sound.hall_level<.001,"lounge sleep stops graphics and hallway sound")
    pad(JOY_BUTTON_B)
    step(22)
    check(not seat.asleep and seat.cabin.in_lounge,"wake at the same table")
    pad(JOY_BUTTON_LEFT_STICK)
    step(19)
    check(seat.rider.place==6 and seat.panel.standing,"stand in observation aisle")
    await shot("aisle")
    axis(JOY_AXIS_LEFT_X,1.)
    step(16)
    axis(JOY_AXIS_LEFT_X,0.)
    step(7)
    check(seat.rider.aisle_position.x> -3.3 and seat.rider.aisle_position.y<=2.642,"controller moves within aisle")
    pad(JOY_BUTTON_LEFT_STICK)
    step(18)
    check(seat.rider.place==4,"L3 chooses nearest booth")
    await shot("reading")
    seat.command("cafe")
    step(18)
    check(seat.rider.place==5,"cafe seat")
    await shot("cafe")
    seat.command("aisle")
    step(16)
    seat.rider.aisle_position=Vector2(0.,2.046)
    seat.aim=Vector2(180.,-7.)
    step(14)
    await shot("return")
    pad(JOY_BUTTON_A)
    step(18)
    check(seat.rider.place==0 and not seat.cabin.in_lounge and not seat.cabin.route.visible,"door returns to the curtained compartment")
    seat.command("curtain")
    key(KEY_J)
    step(22)
    check(seat.cabin.in_lounge and seat.cabin.route.visible,"J opens panorama seat")
    pad(JOY_BUTTON_B)
    step(18)
    check(not seat.cabin.in_lounge and seat.cabin.objects.Pane.visible and seat.cabin.objects.Receiver.visible and not seat.cabin.lounge.visible,"B restores the sleeper and receiver")
    seat.command("stand")
    step(14)
    seat.rider.walk_position=Vector2(0.,2.)
    seat.settings.door=true
    seat.aim=Vector2(180.,0.)
    step(18)
    pad(JOY_BUTTON_A)
    step(15)
    check(seat.cabin.in_lounge,"open doorway leads to lounge")
    key(KEY_SPACE)
    step(15)
    check(not seat.cabin.in_lounge and seat.cabin.route.visible,"Space returns without resetting the ride")


func click(pos:Vector2,button:MouseButton=MOUSE_BUTTON_LEFT) -> void:
    var ev:=InputEventMouseButton.new()
    ev.button_index=button
    ev.position=pos
    ev.pressed=true
    seat._input(ev)
    ev.pressed=false
    seat._input(ev)

func menu_checks() -> void:
    # A physical press can arrive twice, even on successive rendered frames.
    # Use the regular input path, including button-up and focus loss.
    var ui=seat.panel
    ui.tab=0
    ui.open("")
    step(4)
    pad(JOY_BUTTON_START)
    step(1)
    key(KEY_ESCAPE)
    check(ui.page=="panel","Start plus mirrored Esc leaves controls open")
    ui.open("")
    step(4)
    key(KEY_ESCAPE)
    pad(JOY_BUTTON_START)
    check(ui.page=="panel","Esc before Start also leaves controls open")
    ui.open("")
    step(4)
    pad(JOY_BUTTON_START)
    pad(JOY_BUTTON_START,4)
    check(ui.page=="panel","two gamepad devices open one menu")
    ui.open("")
    step(4)
    pad(JOY_BUTTON_START)
    click(Vector2(20.,20.),MOUSE_BUTTON_RIGHT)
    check(ui.page=="panel","mirrored right-click leaves controls open")
    ui.open("")
    step(4)
    pad(JOY_BUTTON_START)
    click(Vector2(20.,20.))
    check(ui.page=="panel","stray desktop click cannot immediately dismiss controls")
    step(4)
    click(Vector2(20.,20.))
    check(ui.page=="","deliberate click outside closes controls")
    ui.open("")
    step(4)
    var held:=InputEventJoypadButton.new()
    held.button_index=JOY_BUTTON_START
    held.pressed=true
    seat._input(held)
    step(6)
    seat._input(held)
    check(ui.page=="panel","held Start cannot toggle a second time")
    held.pressed=false
    seat._input(held)
    step(3)
    pad(JOY_BUTTON_START)
    check(ui.page=="","a fresh Start press can close the menu")
    ui.open("")
    step(4)
    var corner:Vector2=seat.get_viewport().get_visible_rect().size-Vector2(51.,49.)
    tap(corner)
    click(corner)
    check(ui.page=="panel","Windows tap with matching mouse click opens once")
    ui.open("")
    step(4)
    click(corner)
    tap(corner)
    check(ui.page=="panel","mouse before touch also opens once")
    ui.open("")
    step(4)
    pad(JOY_BUTTON_BACK)
    key(KEY_T)
    check(ui.page=="ticket","View plus mapped T keeps ticket visible")
    ui.open("panel")
    ui.tab=1
    ui.selected=ui.rows().find("read")
    step(4)
    pad(JOY_BUTTON_A)
    key(KEY_ENTER)
    check(ui.page in ui.PRINTS,"A plus mapped Enter cannot dismiss the printed page")
    step(4)
    pad(JOY_BUTTON_DPAD_DOWN)
    check(ui.page in ui.PRINTS,"D-pad does not dismiss an open book or ticket")
    pad(JOY_BUTTON_B)
    key(KEY_ESCAPE)
    check(ui.page=="panel","B plus Esc backs out only one level")
    ui.open("")
    step(4)
    pad(JOY_BUTTON_START)
    pad(JOY_BUTTON_DPAD_DOWN)
    check(ui.page=="panel" and ui.selected==1,"D-pad works immediately after opening controls")
    step(6)
    pad(JOY_BUTTON_B)
    check(ui.page=="","B still dismisses controls")
    held.pressed=true
    seat._input(held)
    seat._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
    ui.open("")
    step(3)
    pad(JOY_BUTTON_START)
    check(ui.page=="panel","losing focus clears held buttons")
    ui.open("")
    step(3)
    seat._input(held)
    seat.joy_connection(0,false)
    ui.open("")
    step(3)
    pad(JOY_BUTTON_START)
    check(ui.page=="panel","reconnected gamepad opens controls")
    ui.open("")

func settle_shelf() -> void:
    while seat.reader.worker:await get_tree().process_frame
    step(3)
    seat.reader._process(.3)

func reading_checks() -> void:
    step(3) # Let the preceding Start event from the hotplug test settle.
    var reader=seat.reader
    seat.panel.tab=1
    var original_seat:int=seat.rider.place
    var music=seat.sound.voices[0].stream
    var distance:float=seat.cabin.route.distance_m
    pad(JOY_BUTTON_START)
    pad(JOY_BUTTON_DPAD_UP)
    check(seat.panel.current()=="books","Room tab has a controller route to Books")
    pad(JOY_BUTTON_A)
    await settle_shelf()
    check(reader.visible and reader.mode=="shelf" and reader.rows.size()>0,"recognise installed Books folder")
    await shot("book-shelf")
    if reader.rows.is_empty():
        reader.leave()
        return
    pad(JOY_BUTTON_A)
    await settle_shelf()
    check(reader.mode=="page" and not reader.book.is_empty(),"controller opens packaged EPUB")
    if reader.book.is_empty():
        reader.leave()
        return
    reader.jump(0)
    reader.help_time=0.
    await shot("book-page")
    if OS.has_feature("template") or OS.get_environment("NIGHT_DICTIONARIES")!="":
        var desk=reader.words
        desk.lex.use(1)
        check("heated" in desk.lex.meaning("incandescent"),"installed English definitions")
        desk.lex.use(2)
        check("haber" in desk.lex.meaning("habíamos"),"installed Spanish conjugations")
        desk.lex.use(3)
        check("chéng shì" in desk.lex.meaning("城市"),"installed Chinese pinyin")
        check(desk.Lexicon.font(ThemeDB.fallback_font).has_char(0x57ce),"Chinese font loaded")
        var row:Dictionary=reader.layout.pages[reader.page][0]
        desk.hover(reader.layout.sheet.position+Vector2(reader.layout.inset+6.,row.y+17.),true)
        check(not desk.selected.is_empty(),"sample word selected on shaped page")
        desk.define()
        await shot("book-dictionary")
        desk.reset()
    pad(JOY_BUTTON_RIGHT_SHOULDER)
    var position:int=reader.offset
    check(position>0,"RB turns a page")
    key(KEY_RIGHT)
    check(reader.page==1 and reader.offset==position,"RB plus mirrored arrow turns one page")
    pad(JOY_BUTTON_X)
    check(reader.flag()>=0,"X places a bookmark")
    reader.note_time=0.
    await shot("book-ribbon")
    pad(JOY_BUTTON_A)
    pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_DPAD_RIGHT)
    check(reader.mode=="options" and reader.prefs.size==3 and reader.offset==position,"type size preserves the reading position")
    await shot("book-settings")
    reader.go("options",reader.TOOLS.find("narrate"))
    pad(JOY_BUTTON_A)
    check(reader.mode=="narrate","controller opens Read aloud")
    await shot("book-narration")
    pad(JOY_BUTTON_DPAD_DOWN)
    check(reader.index==1,"controller reaches start from page")
    pad(JOY_BUTTON_B)
    step(4)
    pad(JOY_BUTTON_Y)
    check(reader.prefs.focus==1 and seat.world.render_target_update_mode==SubViewport.UPDATE_DISABLED,"true black focus suspends the 3D view")
    await shot("book-focus")
    pad(JOY_BUTTON_Y)
    pad(JOY_BUTTON_LEFT_SHOULDER)
    check(reader.page==0 and seat.world.render_target_update_mode==SubViewport.UPDATE_ALWAYS,"LB and focus return to the live window")
    reader._process(.3)
    step(3)
    # A tap on printed text now opens a definition. Target the actual margin.
    var leaf:Rect2=reader.layout.sheet
    tap(leaf.position+Vector2(leaf.size.x-reader.layout.inset*.5,leaf.size.y*.5))
    check(reader.page==1,"right page margin turns with touch")
    reader._process(.3)
    pad(JOY_BUTTON_A)
    pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_A)
    pad(JOY_BUTTON_A)
    check(reader.mode=="page" and reader.flag()>=0 and reader.offset==position,"controller returns to a bookmark")
    pad(JOY_BUTTON_B)
    step(4)
    check(not reader.visible and seat.panel.page=="" and seat.rider.place==original_seat,"B closes book into the same seat")
    check(seat.sound.voices[0].stream==music and seat.cabin.route.distance_m!=distance,"journey and radio continue during reading")
    key(KEY_B)
    await settle_shelf()
    key(KEY_ENTER)
    await settle_shelf()
    check(reader.offset==position and reader.flag()>=0,"reopen at saved passage with keyboard")
    await reading_controls(position)
    await reading_styles(position)
    step(3)
    key(KEY_ESCAPE)
    step(5)
    seat.command("lounge")
    step(15)
    seat.command("reading")
    step(15)
    seat.command("pages")
    await settle_shelf()
    pad(JOY_BUTTON_A)
    await settle_shelf()
    check(seat.cabin.in_lounge and reader.mode=="page","reading booth book opens the personal shelf")
    reader.help_time=0.
    await shot("book-booth")
    pad(JOY_BUTTON_LEFT_STICK)
    step(2)
    check(seat.glass_camera.current and reader.window_only(),"reading booth uses its own window bay")
    await shot("book-booth-window")
    pad(JOY_BUTTON_B)
    check(seat.camera.current and not reader.visible,"close from the window restores the booth camera")

func reading_controls(position:int) -> void:
    var r=seat.reader
    var ui=seat.panel
    var start:Vector2=seat.aim
    var eye:Vector3=seat.camera.position
    axis(JOY_AXIS_RIGHT_X,.72)
    axis(JOY_AXIS_LEFT_Y,-1.)
    step(4)
    axis(JOY_AXIS_RIGHT_X,0.)
    axis(JOY_AXIS_LEFT_Y,0.)
    check(absf(seat.aim.x-start.x)>6. and seat.camera.position==eye and r.offset==position,"stick pans behind text without walking")
    pad(JOY_BUTTON_RIGHT_STICK)
    step(5)
    check(seat.aim==seat.rider.DEFAULT_VIEW[seat.rider.place],"R3 recentres the view in place")
    start=seat.aim
    var finger:=InputEventScreenTouch.new()
    finger.index=2
    finger.pressed=true
    finger.position=r.layout.sheet.position+Vector2(-61.,150.)
    seat._input(finger)
    var drag:=InputEventScreenDrag.new()
    drag.index=2
    drag.position=finger.position+Vector2(94.,15.)
    drag.relative=drag.position-finger.position
    seat._input(drag)
    finger.position=drag.position
    finger.pressed=false
    seat._input(finger)
    check(seat.aim.x>start.x+1. and r.visible and r.offset==position,"touch drag into page stays a camera gesture")
    var down:=InputEventMouseButton.new()
    down.button_index=MOUSE_BUTTON_LEFT
    down.pressed=true
    down.position=Vector2(125,202)
    seat._input(down)
    var mouse:=InputEventMouseMotion.new()
    mouse.relative=Vector2(-94.,-15.)
    mouse.position=down.position+mouse.relative
    seat._input(mouse)
    down.pressed=false
    down.position=mouse.position
    seat._input(down)
    check(seat.aim.is_equal_approx(start) and r.visible and r.offset==position,"mouse drag on window keeps the book open")
    pad(JOY_BUTTON_A)
    for i in 3:pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_DPAD_LEFT)
    key(KEY_LEFT)
    check(r.prefs.width==1 and r.offset==position and r.flag()>=0,"mirrored controls adjust page width once")
    pad(JOY_BUTTON_DPAD_LEFT)
    pad(JOY_BUTTON_B)
    r.help_time=0.
    step(5)
    var narrow:float=r.layout.sheet.size.x
    check(r.mode=="page" and narrow==512. and r.offset==position and r.flag()>=0,"narrow layout retains passage and bookmark")
    await shot("book-narrow")
    for i in 4:key(KEY_EQUAL)
    check(r.layout.sheet.size.x>narrow+400 and r.offset==position and r.flag()>=0,"keyboard expands page without losing passage")
    await shot("book-wide")
    for i in 2:key(KEY_MINUS)
    step(3)
    var old_band:int=seat.settings.band
    pad(JOY_BUTTON_DPAD_UP)
    key(KEY_UP)
    await tune_settle()
    check(seat.settings.band==(old_band+1)%5 and seat.sound.track==seat.sound.wanted and r.offset==position,"tune from page once with mirrored D-pad and arrow")
    await shot("book-station")
    key(KEY_BRACKETLEFT)
    await tune_settle()
    check(seat.settings.band==old_band,"bracket key returns to previous station")
    step(3)
    pad(JOY_BUTTON_START)
    key(KEY_ESCAPE)
    check(ui.page=="panel" and ui.tab==3 and ui.from_book and not r.visible,"Start and mirrored Esc open Picture from book")
    await benchmark_checks()
    var old_quality:int=seat.settings.quality
    pad(JOY_BUTTON_DPAD_RIGHT)
    key(KEY_RIGHT)
    check(seat.settings.quality==(old_quality+1)%6,"adjust graphics once from the open book")
    pad(JOY_BUTTON_DPAD_LEFT)
    pad(JOY_BUTTON_LEFT_SHOULDER)
    pad(JOY_BUTTON_LEFT_SHOULDER,1)
    check(ui.tab==2,"one LB reaches Radio from reading settings")
    for i in 2:pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_A)
    check(ui.page=="library","music library opens on top of reading session")
    pad(JOY_BUTTON_B)
    check(ui.page=="panel","library backs out to general controls")
    pad(JOY_BUTTON_B)
    key(KEY_ESCAPE)
    check(r.visible and ui.page=="books" and not ui.from_book and r.offset==position and r.flag()>=0,"B returns to exact passage even with mirrored Esc")
    step(3)
    pad(JOY_BUTTON_BACK)
    var powered:bool=seat.settings.radio
    key(KEY_R)
    check(ui.page=="panel" and ui.current()=="band" and seat.settings.radio==powered,"View and mirrored R open Station without toggling power")
    await shot("book-radio")
    for i in 5:pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_DPAD_RIGHT)
    check(ui.current()=="shuffle" and seat.settings.shuffle and ui.from_book,"shuffle from an open book")
    pad(JOY_BUTTON_DPAD_LEFT)
    step(3)
    pad(JOY_BUTTON_B)
    step(3)
    key(KEY_TAB)
    check(ui.from_book and ui.tab==3,"Tab opens general settings while reading")
    step(3)
    key(KEY_ESCAPE)
    r._process(.3)
    if screen:
        await shot("book-resumed")
        tap(r.layout.sheet.end-Vector2(135.,27.))
        check(ui.from_book and ui.current()=="band","tap Radio in the page footer")
        step(3)
        pad(JOY_BUTTON_B)
        step(3)
        tap(r.layout.sheet.end-Vector2(62.,27.))
        check(ui.from_book and ui.tab==3,"tap Menu in the page footer")
        step(3)
        pad(JOY_BUTTON_B)
    step(3)
    pad(JOY_BUTTON_Y)
    var frozen:Vector2=seat.aim
    axis(JOY_AXIS_RIGHT_Y,.92)
    step(5)
    axis(JOY_AXIS_RIGHT_Y,0.)
    check(seat.aim==frozen and not r.live_view(),"focus mode ignores hidden camera motion")
    pad(JOY_BUTTON_START)
    step(3)
    pad(JOY_BUTTON_B)
    check(r.visible and r.prefs.focus==1 and seat.world.render_target_update_mode==SubViewport.UPDATE_DISABLED,"settings restore black focus and rendering limit")
    pad(JOY_BUTTON_Y)
    pad(JOY_BUTTON_A)
    pad(JOY_BUTTON_DPAD_DOWN)
    step(3)
    pad(JOY_BUTTON_START)
    step(3)
    pad(JOY_BUTTON_B)
    check(r.visible and r.mode=="options" and r.index==1 and r.offset==position,"reader settings cursor survives general menu")
    pad(JOY_BUTTON_B)

    step(4)
    pad(JOY_BUTTON_START)
    for i in 2:pad(JOY_BUTTON_RIGHT_SHOULDER)
    pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_A)
    step(12)
    check(seat.asleep and not r.visible and not seat.screen.visible,"sleep from book turns off the display")
    pad(JOY_BUTTON_X)
    step(12)
    check(r.visible and not seat.asleep and r.offset==position and r.flag()>=0,"wake into same book with bookmark intact")

func reading_styles(position:int) -> void:
    var r=seat.reader
    var aim:Vector2=seat.aim
    var zoom:float=seat.zoom
    var origin:Rect2=r.layout.sheet
    r.note_time=0.
    r._process(.3)
    pad(JOY_BUTTON_A)
    for i in 4:pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_A)
    check(r.mode=="display" and r.index==0,"A opens the Page & window preview")
    pad(JOY_BUTTON_DPAD_RIGHT)
    key(KEY_RIGHT)
    check(r.window_only() and seat.glass_camera.current,"select window once with mirrored D-pad and arrow")
    pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_DPAD_LEFT)
    check(r.layout.sheet.position.x==r.size.x-origin.end.x and r.layout.sheet.size==origin.size,"left page mirrors the right page")
    pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_DPAD_RIGHT)
    pad(JOY_BUTTON_B)
    step(3)
    r.help_time=0.
    check(r.prefs.paper==r.OLED and r.live_view() and not r.full_black(),"page-only OLED keeps the live window")
    await shot("book-oled")
    pad(JOY_BUTTON_A)
    for i in 4:pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_A)
    for i in 2:pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_DPAD_RIGHT)
    pad(JOY_BUTTON_B)
    check(r.text_only() and r.prefs.blur==0,"transparent text starts with no blur")
    await shot("book-glass")
    key(KEY_H)
    check(r.mode=="glance" and seat.glass_camera.current and not r.text_only(),"look outside hides the entire reader")
    await shot("book-window")
    pad(JOY_BUTTON_A)
    check(r.text_only() and r.offset==position and r.flag()>=0,"return from scenery to marked passage")
    r._process(.3)
    tap(r.layout.sheet.position+Vector2(120.,25.))
    check(r.controls_time>0. and r.mode=="page","tap the transparent page header to reveal controls")
    r._process(4.2)
    check(r.controls_time==0.,"transparent page controls hide again")
    pad(JOY_BUTTON_A)
    for i in 4:pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_A)
    for i in 3:pad(JOY_BUTTON_DPAD_DOWN)
    pad(JOY_BUTTON_DPAD_RIGHT)
    check(seat.grade.get_shader_parameter("reading_blur")>0.,"soft blur reaches the preview")
    pad(JOY_BUTTON_DPAD_RIGHT)
    await shot("book-preview")
    pad(JOY_BUTTON_B)
    check(r.prefs.blur==2 and seat.grade.get_shader_parameter("reading_blur")==7.,"strong blur follows the page")
    await shot("book-blur")
    step(3)
    pad(JOY_BUTTON_START)
    check(not seat.glass_camera.current and seat.grade.get_shader_parameter("reading_blur")==0.,"general settings clear reading effects")
    step(3)
    pad(JOY_BUTTON_B)
    check(r.text_only() and seat.glass_camera.current and seat.grade.get_shader_parameter("reading_blur")==7.,"back to the same blurred window after settings")
    axis(JOY_AXIS_RIGHT_X,.9)
    axis(JOY_AXIS_TRIGGER_RIGHT,.8)
    step(6)
    axis(JOY_AXIS_RIGHT_X,0.)
    axis(JOY_AXIS_TRIGGER_RIGHT,0.)
    check(seat.glass_pan.x>0. and seat.glass_zoom>0. and seat.aim==aim and seat.zoom==zoom,"window pan and zoom preserve seat framing")
    pad(JOY_BUTTON_RIGHT_STICK)
    check(seat.glass_pan==Vector2.ZERO and seat.glass_zoom==0.,"R3 resets just the window")
    pad(JOY_BUTTON_Y)
    check(r.full_black() and not r.text_only() and not seat.glass_camera.current,"full black focus overrides transparent window")
    pad(JOY_BUTTON_Y)
    check(r.text_only() and r.window_only(),"leaving focus restores the reading style")
    key(KEY_P)
    check(r.layout.sheet==origin and is_equal_approx(seat.grade.get_shader_parameter("page_rect").x,origin.position.x/r.size.x),"P moves the column and blur back to the right")
    pad(JOY_BUTTON_LEFT_STICK)
    check(seat.camera.current and seat.aim==aim and seat.zoom==zoom,"L3 restores original cabin angle and zoom")
    r.adjust("still",1)
    key(KEY_H)
    check(seat.glass_camera.current and seat.world.render_target_update_mode==SubViewport.UPDATE_ALWAYS,"look outside temporarily overrides still cabin")
    r._process(.3)
    tap(Vector2(10.,20.))
    check(r.mode=="page" and seat.camera.current and not r.live_view(),"tap restores still cabin from the window")
    r.adjust("still",1)
    r.adjust("blur",1)
    r.adjust("paper",1)
    check(r.offset==position and r.flag()>=0 and r.prefs.paper==r.PAPER,"page style changes preserve text anchor and bookmark")
