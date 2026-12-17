extends SceneTree
## A single off-line rearward exposure, taken from the middle of the window.
## Store pre-grade colour. The rain shader reprojects it onto a rear wall.
func _initialize() -> void:render.call_deferred()

func render() -> void:
    var seat=load("res://night.tscn").instantiate()
    seat.test_mode=true
    root.add_child(seat)
    seat.set_process(false)
    seat.settings.ceiling=true
    seat.settings.bedside=false
    seat.cabin.furnishings(0.,seat.settings,false,true)
    seat.cabin.move(0.,.82,0.,0.,.6,0.)
    seat.camera.position=Vector3(0.,1.31,0.)
    seat.camera.rotation=Vector3(0.,PI,0.)
    seat.camera.fov=68.
    seat.camera.near=.92
    seat.camera.make_current()
    seat.world.size=Vector2i(960,600)
    seat.world.render_target_update_mode=SubViewport.UPDATE_ALWAYS
    for i in 3:await RenderingServer.frame_post_draw
    var img:Image=seat.world.get_texture().get_image()
    img.convert(Image.FORMAT_RGB8)
    if img.save_png(OS.get_environment("NIGHT_REFLECTION"))!=OK:
        quit(1)
        return
    seat.set_process(true)
    seat.command("quit")
