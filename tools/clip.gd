extends SceneTree
## Reproduce a short passage in the actual cabin at 24 fixed frames per second.
var seat
var frames:=0
func _initialize() -> void:
    if not OS.has_feature("movie"):
        quit(1)
        return
    seat=load("res://night.tscn").instantiate()
    seat.test_mode=true
    seat.settings.track=14
    seat.settings.band=2
    seat.settings.level=.68
    seat.settings.rain=.64
    seat.settings.ceiling=true
    seat.settings.hints=false
    seat.rider.place=1
    seat.rider.next=1
    seat.rider.walk_position=Vector2(-.31,2.833)
    seat.aim=Vector2(-7.,-16.)
    seat.view=seat.aim
    root.add_child(seat)
    seat.camera.fov=67.
    seat.cabin.route.distance_m=2923.
    seat.cabin.route.metres=2923.
    seat.cabin.route.plate_phase=.683
    seat.cabin.pole_phase=17.
    seat.entrance=.20
    seat.panel.hints=0.

func _process(_dt:float) -> bool:
    frames+=1
    var t:=smoothstep(10.,119.,float(frames))
    if frames<128:
        seat.aim=Vector2(-7.-41.*t,-16.-6.*t)
        seat.rider.walk_position=Vector2(-.31-.4*t,2.833-.44*t)
    if frames==112:seat.command("ceiling")
    if frames==136:seat.command("bed")
    if frames==219:seat.command("centre")
    if frames==242:seat.command("tea")
    if frames==326:seat.command("quit")
    return frames>361
