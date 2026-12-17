extends SceneTree
# Diagnostic views of the fully modelled room. No player preference writes.
var seat
func _initialize() -> void: run.call_deferred()

func run() -> void:
    seat=load("res://night.tscn").instantiate()
    seat.test_mode=true
    root.add_child(seat)
    seat.test_mode=true
    seat.set_process(false)
    seat.entrance=1.
    seat.panel.hints=0.
    seat.settings.merge({"door":false,"ceiling":false,"bedside":false,"reflect":.77,"mist":.22,"dial":.81},false)
    seat.apply_picture()
    seat._process(.02)
    seat.cabin.furnishings(.016,seat.settings,false,true)
    var cam=seat.camera
    for data in [
        ["window",Vector3(.073,1.32,1.55),3.,-8.65,54.],
        ["arrival",Vector3(-.36,1.57,2.87),-10.,-16.,67.],
        ["bunk",Vector3(-.72,1.51,2.366),-59.,-22.,68.],
        ["back",Vector3(.10,1.55,1.4),-180.,-14.,70.],
        ["coat",Vector3(.29,1.57,2.84),44.,-12.,68.],
        ["bed",Vector3(.973,.912,2.185),25.,4.,65.],
        ["ajar",Vector3(.28,1.54,1.38),175.,-8.,68.],
        ["night",Vector3(-.45,1.55,2.871),-14.,-15.,67.]]:
        if data[0]=="arrival":seat.settings.ceiling=true
        if data[0]=="bed":seat.settings.ceiling=false
        if data[0]=="ajar":
            seat.settings.door=true
            seat.settings.bedside=true
        seat.cabin.furnishings(.016,seat.settings,data[0]=="bed",true)
        cam.position=data[1]
        cam.rotation_degrees=Vector3(data[3],data[2],0)
        cam.fov=data[4]
        for key in ["tea","lamp","dial"]:seat.grade.set_shader_parameter(key,Vector2(-5,-5))
        await RenderingServer.frame_post_draw
        await RenderingServer.frame_post_draw
        root.get_texture().get_image().save_png(OS.get_environment("NIGHT_CAPTURES")+"/"+data[0]+".png")
    seat.set_process(true)
    seat.command("quit")
