extends SceneTree
## Drive the public Picture command with a real clock. No personal settings.
## For a quick repeatability check set NIGHT_BENCH_STEP=1.
var seat
var stage:=-1
var folder:=OS.get_environment("NIGHT_CAPTURES")

func _initialize() -> void:run.call_deferred()

func snap(id:String) -> void:
    await RenderingServer.frame_post_draw
    if folder!="" and DisplayServer.get_name()!="headless":
        root.get_texture().get_image().save_png(folder+"/"+id+".png")

func run() -> void:
    seat=load("res://night.tscn").instantiate()
    seat.test_mode=true
    root.add_child(seat)
    seat.entrance=1.
    seat.settings.tone=4
    seat.settings.limit=1
    seat.settings.test_run=int(OS.get_environment("NIGHT_TEST_RUN"))
    if OS.get_environment("NIGHT_TIER")!="":seat.settings.quality=int(OS.get_environment("NIGHT_TIER"))
    seat.apply_picture()
    seat.command("menu")
    seat.panel.tab=3
    seat.panel.selected=seat.panel.rows().find("benchmark")
    await snap("picture")
    var start_nodes:=get_node_count()
    var study=seat.benchmark
    var manual:=OS.get_environment("NIGHT_BENCH_STEP")=="1"
    seat.set_process(not manual)
    seat.panel.navigate("accept")
    var end:=Time.get_ticks_usec()+50000000
    while study.active and not study.done and Time.get_ticks_usec()<end:
        if manual:
            var t:int=study.start_us
            study.tick(t+1500000)
            for j in range(1,5):study.tick(t+1500000+j*16000)
            await snap("view-%d"%study.stage)
            study.tick(t+7500000)
        else:await process_frame
    if not study.done:
        push_error("Benchmark did not finish")
        quit(1)
        return
    print(study.summary)
    await snap("finished")
    study.close()
    await process_frame
    await process_frame
    if get_node_count()!=start_nodes or not seat.camera.current:
        push_error("Scene did not return cleanly")
        quit(1)
        return
    print("PASS benchmark releases its scene and restores the previous camera")
    seat.set_process(true)
    seat.command("quit")
