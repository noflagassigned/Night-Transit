extends Control
## A private route and reader use the actual render target and picture settings.
## The passenger, open book, radio and route are never replaced.
const Sleeper=preload("res://world/sleeper.gd")
const Reader=preload("res://reading/reader.gd")
const Options=preload("res://panel.gd")
const NAMES=["Lit apartments","Station canopy","Rain on glass","Reading • blur"]
const START=[45.,276.,52.,86.]
const NEW_VIEWS=["Elevated road","River approach","Ferry crossing","Bakery • blur"]
const NEW_START=[77.,520.,1018.,1815.]
const RAIN_VIEWS=["Tram • rain","Inland Sea","District • fog","Reading • blur","Clearing"]
const RAIN_START=[32.,2640.,184.,1173.,3080.]
const RAIN_REGIONS=[12,11,10,12,11]
const Weather=preload("res://world/weather.gd")
const PROFILES=[Weather.HEAVY,Weather.AFTER,Weather.FOG,Weather.SNOW,Weather.HEAVY]
var weather_run:=false
var count:=4
var duration_us:=7500000
var crossing:=false
var uncapped:=false
var original_cap:=0
var original_sync:=DisplayServer.VSYNC_ENABLED
var sync_changed:=false
var timing_active:=false
var comparison:=""
var last_runs:={}
const WARM_US=1500000
const LENGTH_US=7500000
const PAPER=Color("e1cba1")
const AMBER=Color("d99459")
const SAGE=Color("8cade0")
const SERIF=preload("res://reading/NotoSerif-Regular.ttf")
var active:=false
var done:=false
var scene:Sleeper
var eye:Camera3D
var page:Reader
var previous:Camera3D
var old_mode:int
var stage:=0
var start_us:=0
var last_us:=0
var all:=PackedInt64Array()
var samples:=PackedInt64Array()
var results:Array[Dictionary]=[]
var target:=40
var summary:=""
var copied:=false
var resolution:=Vector2i()
var progress:=-1
var parameters:={}
@onready var seat=get_parent()

func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter=Control.MOUSE_FILTER_IGNORE
    hide()

func start() -> void:
    if active:return
    var sample:=Reader.Shelf.load_book("res://reading/bakery.ntsample")
    if sample.error!="":
        seat.panel.notify("The benchmark story is missing. Check the game files.")
        return
    parameters=seat.DEFAULTS.duplicate()
    for key in ["quality","limit","tone","grain","reflect","mist","dial","spill","test_run"]:
        parameters[key]=seat.settings[key]
    resolution=get_window().size
    weather_run=parameters.test_run>=4
    count=RAIN_VIEWS.size() if weather_run else NAMES.size()
    duration_us=360000000 if parameters.test_run==6 else LENGTH_US
    crossing=parameters.test_run in [1,3]
    uncapped=parameters.test_run in [2,3,5]
    target=60 if uncapped else [30,40,45,60,40][parameters.limit]
    original_cap=Engine.max_fps
    timing_active=true
    if uncapped:
        Engine.max_fps=0
        if DisplayServer.get_name()!="headless":
            original_sync=DisplayServer.window_get_vsync_mode()
            sync_changed=original_sync!=DisplayServer.VSYNC_DISABLED
            if sync_changed:DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
    previous=seat.world.get_camera_3d()
    old_mode=seat.world.render_target_update_mode
    seat.cabin.hide()
    seat.panel.hide()
    seat.navigation.reset()
    scene=Sleeper.new()
    seat.world.add_child(scene)
    scene.quality(parameters.quality)
    scene.furnishings(0.,parameters,false,true)
    eye=Camera3D.new()
    eye.near=.02
    scene.add_child(eye)
    eye.make_current()
    page=Reader.new()
    add_child(page)
    get_window().files_dropped.disconnect(page.dropped)
    page.mode="page"
    page.book=sample
    page.prefs.paper=Reader.CLEAR
    page.prefs.blur=2
    page.reflow()
    seat.world.render_target_update_mode=SubViewport.UPDATE_ALWAYS
    active=true
    done=false
    copied=false
    summary=""
    var luminance:=clampf(seat.panel.brightness,.48,1.)
    self_modulate=Color(luminance,luminance,luminance,1.)
    show()
    all.clear()
    results.clear()
    begin_stage(0,Time.get_ticks_usec())

func begin_stage(which:int,now:int) -> void:
    stage=which
    start_us=now
    last_us=now
    samples.clear()
    progress=-1
    var route:=scene.route
    var station:=stage==1 and not crossing and not weather_run
    # Jump cuts bypass normal coast-out motion. Retire the departing canopy
    # explicitly so it cannot remain parked in front of the next view.
    route.platform.place(0.,Vector4.ZERO,false,0.)
    route.set_region(9 if station else (7 if stage==2 else 0))
    route.change=1.
    route.road_height=0. if stage in [1,2] else 1.
    route.station_phase=.1735
    route.speed=5.7 if station else 13.8
    route.material_ids.fill(-1)
    if weather_run:
        route.set_region(RAIN_REGIONS[stage]+1)
        route.change=1.
        route.road_height=1. if stage==2 else 0.
        route.weather.start(PROFILES[stage],.94)
    else:route.weather.start(Weather.MANUAL,.94)
    if crossing:route.place_tour(NEW_START[stage])
    scene.pole_phase=10.
    scene.streams.elapsed=0.
    eye.position=Vector3(.073,1.32,1.55)
    eye.rotation_degrees=Vector3(-8.65,3.,0.)
    eye.fov=54.
    if stage>=2:
        eye.position=Vector3(0.,1.306,.43)
        eye.rotation=Vector3.ZERO
        eye.fov=minf(67.,rad_to_deg(2.*atan(1.16*resolution.y/resolution.x)))
    page.visible=stage==3
    seat.update_reading_blur(page)
    render_pose(0.,0.)
    queue_redraw()

func render_pose(seconds:float,dt:float) -> void:
    # Position on the line comes from a monotonic clock. Slow frames visit
    # the same extent of track instead of making a shorter, easier run.
    var route:=scene.route
    var speed:=5.7 if stage==1 and not crossing and not weather_run else 13.8
    var distance:float=(RAIN_START[stage] if weather_run else (NEW_START[stage] if crossing else START[stage]))+speed*seconds
    route.distance_m=distance
    route.metres=distance
    route.station_phase=.1735+seconds*speed/470.
    route.plate_phase=.51+seconds*speed/1430.
    route.traffic_time=fposmod(seconds*.063,5.)
    scene.pole_phase=fposmod(10.+seconds*speed,42.)
    scene.clock=4.5+seconds
    for i in 3:scene.phase[i]=fposmod([.074,.5,.293][i]+seconds*speed/[3080.,923.,367.4][i],1.)
    scene.furnishings(dt,parameters,false)
    # All distances were set above. Advance the glass separately in fixed steps.
    var wet:=.94
    if weather_run:
        # Same vehicle passes even when sampling at very different frame rates.
        var offset:=fposmod(seconds+56.,121.)-60.5
        route.events.tram=offset*.193
        route.events.ferry=offset*.071
        route.events.seconds=seconds
        route.events.beacon=(seconds-7.)*.052
        if stage==4:
            var t:=smoothstep(1.5,7.4,seconds if duration_us==LENGTH_US else (30.-absf(fposmod(seconds,60.)-30.))*.25)
            route.weather.state=Weather.PROFILES[Weather.HEAVY].lerp(Weather.PROFILES[Weather.CLEAR],t)
            route.weather.water=1.-.82*t
            route.weather.pavement=1.-.37*t
        wet=route.weather.state.x
    if route.tier>0:scene.streams.advance(dt,wet)
    scene.move(0.,.77,0.,wet,.78,parameters.spill)
    seat.set_grade_pose(scene,eye,stage>=2,.77,.78,1.)

static func stats(times:PackedInt64Array,hz:int) -> Dictionary:
    var ordered:=times.duplicate()
    ordered.sort()
    var n:=ordered.size()
    var missed:=0
    var late:=0
    var stalls:=0
    var total:=0
    for t in ordered:
        total+=t
        if t*hz>1000000:missed+=1
        if t*hz>1500000:late+=1
        if t>50000:stalls+=1
    var median:float=(ordered[(n-1)/2]+ordered[n/2])*.0005
    return {"n":n,"fps":1000000.*n/total,"median":median,"p95":ordered[ceili(n*.95)-1]*.001,
        "p99":ordered[ceili(n*.99)-1]*.001,"missed":missed,"late":late,"stalls":stalls,"pct":100.*late/n,"max_ms":ordered[-1]*.001}

func tick(now:int) -> void:
    if resolution!=get_window().size:
        close()
        seat.panel.notify("Display changed. Run the benchmark again.")
        return
    if done or now<=last_us:return
    var elapsed:=now-start_us
    var step:=now-last_us
    if last_us-start_us>=WARM_US:
        samples.append(step)
    last_us=now
    if elapsed>=duration_us:
        if samples.is_empty():
            close()
            seat.panel.notify("No complete frames. Run the benchmark again.")
            return
        results.append(stats(samples,target))
        all.append_array(samples)
        if stage+1<count:begin_stage(stage+1,now)
        else:finish()
        return
    render_pose(elapsed*.000001,minf(.1,step*.000001))
    var pct:=int(100.*(stage+float(elapsed)/duration_us)/count)
    if pct!=progress:
        progress=pct
        queue_redraw()

func details() -> String:
    return "%s    /    %s    /    %d × %d    /    %s"%[Options.CHOICES.quality[parameters.quality],
        "Uncapped*" if uncapped else Options.CHOICES.limit[parameters.limit],resolution.x,resolution.y,Options.CHOICES.tone[parameters.tone]]

func restore_limit() -> void:
    if not timing_active:return
    timing_active=false
    if sync_changed:
        DisplayServer.window_set_vsync_mode(original_sync)
        sync_changed=false
    Engine.max_fps=original_cap

func finish() -> void:
    restore_limit()
    results.append(stats(all,target))
    done=true
    page.hide()
    seat.update_reading_blur(page)
    seat.world.render_target_update_mode=SubViewport.UPDATE_DISABLED
    summary="Night Transit %s • %s\n"%[ProjectSettings.get_setting("application/config/version"),details()]
    summary+="%s • internal %s • grain %s • target %d fps • %.1f s per view after 1.5 s warm-up\n"%[
        RenderingServer.get_video_adapter_name(),seat.world.size,parameters.grain,target,(duration_us-WARM_US)*.000001]
    summary+="Route %s. Late > %.2f ms. Strict > %.2f ms. Stall > 50 ms.\n"%[Options.CHOICES.test_run[parameters.test_run],1500./target,1000./target]
    if uncapped:summary+="* In-game cap removed. The display or driver can still limit throughput.\n"
    summary+="View | FPS | median ms | p95 ms | p99 ms | max ms | late | stalls | strict / frames\n"
    for i in results.size():
        var row:=results[i]
        summary+="%s | %.1f | %.2f | %.2f | %.2f | %.2f | %d | %d | %d / %d\n"%[title(i),row.fps,row.median,row.p95,row.p99,row.max_ms,row.late,row.stalls,row.missed,row.n]
    var key:="%s/%s/%s/%s/%s/%s/%s/%s"%[resolution,parameters.test_run,parameters.limit,parameters.tone,
        parameters.grain,parameters.reflect,parameters.mist,parameters.spill]
    comparison=last_runs.get(key,"")
    if comparison!="":summary+="Previous run • "+comparison+"\n"
    last_runs[key]="%s   ·   %.1f fps   ·   P99 %.2f ms   ·   %d stalls"%[
        Options.CHOICES.quality[parameters.quality],results[-1].fps,results[-1].p99,results[-1].stalls]
    queue_redraw()

func title(i:int) -> String:
    if i>=count:return "All views"
    if weather_run:return RAIN_VIEWS[i]
    return NEW_VIEWS[i] if crossing else NAMES[i]

func close() -> void:
    if not active:return
    active=false
    restore_limit()
    page.hide()
    page.queue_free()
    scene.hide()
    scene.queue_free()
    previous.make_current()
    seat.world.render_target_update_mode=old_mode
    seat.cabin.show()
    seat.panel.show()
    seat.navigation.reset()
    seat.pointer=-1
    seat.turning=false
    seat.update_reading_blur()
    hide()

func handle(event:InputEvent) -> void:
    if not event.is_pressed() or event.is_echo():return
    var action:String=seat.menu_action(event)
    if event.device==InputEvent.DEVICE_ID_EMULATION:return
    var copy:bool=(event is InputEventKey and event.keycode==KEY_C) or (event is InputEventJoypadButton and event.button_index==JOY_BUTTON_X)
    if action=="pointer" and done:copy=copy_box().has_point(event.position)
    if done and copy:
        DisplayServer.clipboard_set(summary)
        copied=true
        queue_redraw()
    elif action in ["escape","menu","back","pointer"] or (done and action=="accept"):
        if action=="pointer" and Time.get_ticks_usec()-start_us<250000:return
        close()
        seat.menu_echo_left=seat.MENU_ECHO_SECONDS
        seat.menu_trigger=action
        seat.menu_device=event.device
        if action=="pointer":seat.menu_point=event.position

func copy_box() -> Rect2:
    return Rect2(size*.5+Vector2(124.,174.),Vector2(254.,55.))

func label(x:float,y:float,content:String,pt:int,color:Color,width:float=-1.) -> void:
    var align:=HORIZONTAL_ALIGNMENT_RIGHT if width>0 else HORIZONTAL_ALIGNMENT_LEFT
    draw_string(SERIF if pt>24 else ThemeDB.fallback_font,Vector2(x,y),content,align,width,pt,color)

func _draw() -> void:
    if not done:
        var origin:=Vector2(32.,size.y-116.)
        draw_set_transform(origin)
        draw_rect(Rect2(0,0,364,86),Color("060d16ee"))
        label(20,32,"%02d   /   %s"%[stage+1,title(stage)],20,PAPER)
        label(20,62,"B   ·   Esc   ·   Tap to stop",16,SAGE)
        label(255,62,"%d%%"%maxi(0,progress),17,AMBER,85.)
        draw_rect(Rect2(0,83,3.64*maxi(0,progress),2),AMBER)
        return
    draw_rect(Rect2(Vector2.ZERO,size),Color(0.,.009,.019,.49))
    draw_set_transform(size*.5-Vector2(408.,258.))
    draw_rect(Rect2(0,0,816,516),Color("080e16fc"))
    draw_rect(Rect2(0,0,816,2),Color("795338"))
    label(36,55,"Night Transit",30,PAPER)
    label(447,53,"AFTER THE RAIN    /    FRAME TIMING" if weather_run else ("CROSSING    /    FRAME TIMING" if crossing else "5.1    /    FRAME TIMING"),16,AMBER,330.)
    label(36,95,details(),18,SAGE)
    label(36,154,"VIEW",16,AMBER)
    for j in 5:label(220.+j*114.,154,["FPS","Median","P95","P99","Late"][j],16,AMBER,100.)
    for i in results.size():
        var row:=results[i]
        var y:=191.+i*(34. if weather_run else 42.)
        var color:=PAPER if i<count else AMBER
        if i==count:draw_rect(Rect2(34.,y-28.,746.,1.),Color("645339"))
        label(36,y,title(i),18,color)
        var columns:=[row.fps,row.median,row.p95,row.p99,row.pct]
        for j in 5:label(220.+j*114.,y,("%.1f"%columns[j])+("%" if j==4 else ""),18,color,100.)
    label(36,396,"Frame times in ms   ·   Late > %.2f   ·   %d over 50 ms   ·   Worst %.1f ms"%[1500./target,results[-1].stalls,results[-1].max_ms],16,SAGE)
    if comparison!="":label(36,424,"Previous    /    "+comparison,16,AMBER)
    elif uncapped:label(36,424,"* The display or driver may still limit performance.",16,SAGE)
    label(36,468,"B   /   Esc     Return to Picture",18,PAPER)
    draw_rect(Rect2(532.,432.,254.,55.),Color("202b2c"))
    label(558,467,"Copied" if copied else "X   /   C     Copy results",18,AMBER)
