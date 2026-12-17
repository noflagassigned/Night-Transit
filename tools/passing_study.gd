extends SceneTree
## Re-run against either checkout. Render the actual game with no personal data.
var seat
var folder:=OS.get_environment("NIGHT_CAPTURES")
var samples:=int(OS.get_environment("NIGHT_SAMPLES"))
var views:=OS.get_environment("NIGHT_VIEWS").split(",",false)
var movie:=OS.get_environment("NIGHT_MOVIE")

func _initialize() -> void:run.call_deferred()

func pose(id:String) -> void:
    var route=seat.cabin.route
    var scenery:int={"terrace":0,"street":0,"mill":0,"bay":7,"sea":7,"rain":7,"stop":9,"platform":9,"canopy":9,"viaduct":5,"city":5}.get(id,1)
    var m:float={"terrace":114.,"street":61.,"mill":820.,"tunnel":1342.,"canopy":294.,"stop":294.,"platform":323.,"viaduct":382.,"city":402.}.get(id,37.)
    route.platform.place(0.,Vector4.ZERO,false,0.)
    route.set_region(scenery)
    route.change=1.
    route.distance_m=m
    route.metres=m
    route.speed=5.7 if scenery==9 else 13.8
    route.plate_phase=.51
    route.station_phase=.1735 if id=="canopy" else .18
    route.road_height=1. if scenery in [0,1,5] else 0.
    for i in route.material_ids.size():route.material_ids[i]=-1
    var tour:={"arc":1070.,"ferry":1063.,"docks":805.,"bridge":1312.,"avenue":109.,"portal":675.,"bakery":1874.,"quay":554.}
    if tour.has(id):
        route.place_tour(tour[id])
        route.rain_gain=.64+.36*cos(TAU*clampf((tour[id]-60.)/1980.,0.,1.))
    else:route.rain_gain=1.
    seat.cabin.phase=[.074,.50,.293]
    seat.cabin.pole_phase=10.
    seat.cabin.clock=4.5
    seat.settings.lamp=id!="unlit"
    seat.lamp=seat.settings.level if seat.settings.lamp else 0.
    seat.settings.bedside=id=="bare"
    seat.cabin.bedside=1. if id=="bare" else 0.
    seat.cabin.pour_time=1. if id=="bare" else 3.
    seat.settings.rain=.95 if id=="rain" else .68
    seat.rain=seat.settings.rain*route.rain_gain
    seat.aim=Vector2(4.,-20.) if id in ["desk","bare"] else seat.HOME
    seat.view=seat.aim
    seat.zoom=18. if id in ["desk","bare"] else 0.
    if id in ["sea","rain","platform","street","mill","ferry","docks","avenue","bakery"]:
        seat.frame_glass()
        seat.glass_camera.make_current()
    else:seat.camera.make_current()

func frame() -> void:
    await process_frame
    seat._process(.04)
    await RenderingServer.frame_post_draw
    RenderingServer.force_sync()

func capture(name:String) -> void:
    if folder=="":return
    var img:=root.get_texture().get_image()
    if img.save_png(folder+"/"+name+".png")!=OK:
        push_error("Capture failed")
        quit(2)

func book() -> void:
    seat.show_books()
    var r=seat.reader
    while r.worker:await process_frame
    var key:=InputEventKey.new()
    key.pressed=true
    key.keycode=KEY_ENTER
    seat._input(key)
    while r.worker:await process_frame
    r.prefs.paper=r.CLEAR
    r.prefs.blur=2
    r.help_time=0.
    r.reflow()
    seat.reading_view()
    if not r.text_only():push_error("Expected the sample book. Set NIGHT_TEST_BOOKS.")

func run() -> void:
    seat=load("res://night.tscn").instantiate()
    seat.test_mode=true
    root.add_child(seat)
    seat.set_process(false)
    seat.entrance=1.
    seat.settings.hints=false
    seat.panel.hints=0.
    seat.settings.limit=4
    if OS.get_environment("NIGHT_CINEMA")=="1":seat.settings.tone=4
    if OS.get_environment("NIGHT_TIER")!="":seat.settings.quality=int(OS.get_environment("NIGHT_TIER"))
    seat.apply_picture()
    print("STUDY display=",root.size," scene=",seat.world.size," render=",RenderingServer.get_video_adapter_name())
    if movie!="":
        pose({"passage":"bay","lit":"street","crossing":"avenue"}.get(movie,movie))
        var count:=int(OS.get_environment("NIGHT_FRAMES"))
        for i in count:
            if movie=="crossing":
                if i==count/3:
                    pose("arc")
                    seat.cabin.route.place_tour(1054.)
                if i==2*count/3:
                    pose("bakery")
                    seat.cabin.route.place_tour(1858.)
            elif movie=="lit":
                if i==count/3:pose("terrace")
                if i==2*count/3:pose("rain")
            elif movie=="passage":
                if i==count/3:pose("canopy")
                if i==2*count/3:pose("tunnel")
                seat.aim=Vector2(3.-2.*sin(TAU*i*3./count),-8.65-1.35*sin(TAU*i*3./count))
            else:
                seat.aim=Vector2(3.-3.*sin(TAU*i/count),-8.65-2.*sin(TAU*i/count))
            await frame()
            capture("%04d"%i)
    for id in views:
        pose(id)
        if id=="book":await book()
        for i in 3:await frame()
        capture(id)
        if samples<=0 or id not in ["seat","sea","book"]:continue
        for i in 3:await frame()
        var ms:=PackedFloat64Array()
        for i in samples:
            var start:=Time.get_ticks_usec()
            await frame()
            ms.append((Time.get_ticks_usec()-start)*.001)
        ms.sort()
        print("STUDY ",id," samples=",samples," median_ms=",snappedf(ms[samples/2],.1)," p95_ms=",snappedf(ms[int(.95*samples)],.1)," max_ms=",snappedf(ms[-1],.1))
    seat.set_process(true)
    seat.command("quit")
