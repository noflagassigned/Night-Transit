extends SceneTree
# Compare the same moving view across revisions on one machine. Use just the
# sample train scene, without input, personal settings or saved books.
var seat
var folder:=OS.get_environment("NIGHT_CAPTURES")
var samples:=int(OS.get_environment("NIGHT_SAMPLES"))

func _initialize() -> void: run.call_deferred()

func run() -> void:
    seat=load("res://night.tscn").instantiate()
    seat.test_mode=true
    root.add_child(seat)
    seat.set_process(false)
    seat.entrance=1.
    seat.settings.hints=false
    seat.panel.hints=0.
    seat.settings.limit=4
    seat.apply_picture()
    print("STUDY display=",root.size," scene=",seat.world.size," render=",RenderingServer.get_video_adapter_name())
    for item in [["seat",1,.51,false],["sea",7,.51,true],["summit",8,.51,true],["skyline",5,.51,true],["harbour",7,.51,false]]:
        var route=seat.cabin.route
        route.set_region(item[1])
        route.change=1.
        route.distance_m=37.
        route.metres=37.
        route.speed=13.8
        route.plate_phase=item[2]
        route.road_height=1. if item[1] in [1,5] else 0.
        seat.cabin.phase=[.074,.50,.293]
        seat.cabin.pole_phase=10.
        seat.cabin.clock=4.5
        if item[3]:seat.glass_camera.make_current()
        else:seat.camera.make_current()
        for i in 3:await frame()
        if folder!="":
            var image:=root.get_texture().get_image()
            var code:=image.save_png(folder+"/"+item[0]+".png")
            if code!=OK:push_error(error_string(code))
        if samples>0 and item[0] in ["seat","sea"]:
            await frame()
            var ms:=PackedFloat64Array()
            for i in samples:
                var start:=Time.get_ticks_usec()
                await frame()
                ms.append((Time.get_ticks_usec()-start)*.001)
            ms.sort()
            print("STUDY ",item[0]," samples=",samples," median_ms=",snappedf(ms[samples/2],.1)," p90_ms=",snappedf(ms[int(.9*samples)],.1))
    seat.set_process(true)
    seat.command("quit")

func frame() -> void:
    await process_frame
    seat._process(.04)
    await RenderingServer.frame_post_draw
    RenderingServer.force_sync()
