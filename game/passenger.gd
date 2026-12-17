extends RefCounted
## The walkable region is an aisle with a wider landing beyond the seat.
## Furniture stays fixed, so swept movement can use its planar footprint.
const SEAT=0
const WALK=1
const BED=2
const PANORAMA=3
const LIBRARY=4
const CAFE=5
const AISLE=6
const DEFAULT_VIEW=[Vector2(3.,-8.65),Vector2(-12.,-14.),Vector2(24.,3.),
    Vector2(1.,-10.),Vector2(29.,-13.),Vector2(-29.,-13.),Vector2(-58.,-11.)]
const LOUNGE_EYES=[Vector3(0.,1.258,1.404),Vector3(-1.916,1.25,1.08),Vector3(1.916,1.25,1.08)]
const BED_EYE=Vector3(.973,.912,2.185)
const SEAT_EYE=Vector3(.073,1.32,1.55)
var place:=0
var next:=0
var aisle_position:=Vector2(-3.382,2.54)
var walk_position:=Vector2(-.25,2.75)
var velocity:=Vector2.ZERO
var touch_id:=-1
var touch_origin:=Vector2.ZERO
var stick:=Vector2.ZERO
var cover:=0.
var foot_distance:=0.
var stride:=false
var glance:=Vector2.ZERO
var pane:=Vector2(0,1.312)
var candidates:Dictionary={}
var lounge_targets:Array=[]

func _init() -> void:
    prepare_lounge()
    # Cab coordinates in metres. Hit volumes are shared across input methods.
    box("lamp",Vector3(-.55,1.138,.304),Vector3(.291,.731,.225))
    box("tea",Vector3(-.515,.925,.608),Vector3(.154,.325,.127))
    box("cup",Vector3(-.296,.839,.457),Vector3(.153,.137,.116))
    box("ticket",Vector3(-.059,.777,.628),Vector3(.263,.022,.14))
    box("pages",Vector3(.395,.792,.644),Vector3(.285,.052,.217))
    box("clock",Vector3(1.31,1.35,2.206),Vector3(.166,.323,.309))
    box("card",Vector3(1.334,1.51,2.79),Vector3(.16,.38,.51))
    box("door",Vector3(.035,1.,3.076),Vector3(.995,2.,.164))
    box("switch",Vector3(-.54,1.151,3.086),Vector3(.111,.21,.073))
    box("switch_right",Vector3(.54,1.151,3.086),Vector3(.111,.21,.073))
    box("ceiling",Vector3(0.,2.226,1.599),Vector3(.424,.124,.824))
    box("bed",Vector3(.985,.414,1.364),Vector3(.901,.745,2.16))
    box("bench",Vector3(-1.068,.773,1.015),Vector3(.606,1.414,1.851))
    box("stool",Vector3(.02,.323,.967),Vector3(.845,.571,.462))

func box(id:String,c:Vector3,size:Vector3) -> void:
    candidates[id]=AABB(c-size*.5,size)

func reset_touch() -> void:
    touch_id=-1
    stick=Vector2.ZERO
    velocity=Vector2.ZERO

func request(dest:int) -> void:
    next=dest
    reset_touch()

func standing() -> bool:
    return place==WALK or place==AISLE

func nearest_seat() -> int:
    if place!=AISLE:return SEAT
    if absf(aisle_position.x)<1.34:return PANORAMA
    return LIBRARY if aisle_position.x<0. else CAFE

func move(dt:float,direction:Vector2,yaw:float) -> void:
    stride=false
    if not standing() or next!=place:return
    var input:=direction.limit_length(1.).rotated(-deg_to_rad(yaw))
    velocity=velocity.move_toward(input*.815,dt*4.3)
    if place==AISLE:
        var dest:=(aisle_position+velocity*dt).clamp(Vector2(-3.64,1.966),Vector2(3.64,2.641))
        foot_distance+=dest.distance_to(aisle_position)
        aisle_position=dest
        if foot_distance>=.54:
            stride=true
            foot_distance-=.54
        return
    var p:=walk_position+velocity*dt
    # Handrail, bed and left bench have fixed clearances for the camera.
    p=p.clamp(Vector2(-.89,1.412),Vector2(.348,2.858))
    if p.x<-.515 and p.y<2.133:
        if walk_position.x<-.515:p.y=2.133
        else:p.x=-.515
    foot_distance+=p.distance_to(walk_position)
    if foot_distance>=.54:
        stride=true
        foot_distance-=.54
    walk_position=p

func eye(recline:float) -> Vector3:
    if place==AISLE:return Vector3(aisle_position.x,1.573,aisle_position.y)
    if place>=PANORAMA:return LOUNGE_EYES[place-PANORAMA]
    if place==WALK:return Vector3(walk_position.x,1.57,walk_position.y)
    if place==BED:return BED_EYE
    return SEAT_EYE+Vector3(0.,-.094,.11)*recline

func hit(camera:Camera3D,ray:Vector3,cabin,curtain:float) -> String:
    var origin:=camera.global_position
    var best:=4.8
    var result:="menu"
    if place>=PANORAMA:return lounge_hit(origin,ray)
    for id in candidates:
        var test=candidates[id].intersects_ray(origin,ray)
        if test==null:continue
        var dist:=origin.distance_to(test)
        if dist<best:
            best=dist
            result=id
    var local:Transform3D=cabin.objects.Receiver.transform.affine_inverse()
    var radio=AABB(Vector3(.055,.767,.16),Vector3(.489,.307,.295)).intersects_ray(local*origin,local.basis*ray)
    if radio!=null and (local*origin).distance_to(radio)<best:
        if radio.y<.884 and radio.x>.266 and radio.x<.361:return "volume"
        if radio.y<.884 and radio.x>.371:return "tune"
        return "radio"
    if result in ["switch","switch_right"]:return "ceiling"
    if result in ["bench","stool"]:return "seat"
    if result=="bed" and place==BED:return "blanket"
    if result=="cup":return "tea"
    if result=="door" and cabin.door>.94 and absf((origin+ray*((3.08-origin.z)/ray.z)).x)<.427:return "lounge"
    if result!="menu":return result
    if ray.z<-.01:
        var p:=origin+ray*((.157-origin.z)/ray.z)
        if absf(p.x)>lerpf(.802,0.,curtain) and absf(p.x)<1.22 and p.y>.68 and p.y<1.87:return "curtain"
        p=origin+ray*((-.036-origin.z)/ray.z)
        if p.y>.90 and p.y<1.77 and absf(p.x)<.834:
            pane=Vector2(p.x,p.y)
            return "wipe"
    return result


func prepare_lounge() -> void:
    # Build all hit volumes once. Seat-sized targets only participate when standing.
    var targets:=[
        ["seat",Vector3(0.,1.084,2.985),Vector3(1.142,2.13,.148)],
        ["radio",Vector3(.364,.914,.408),Vector3(.493,.297,.283)],
        ["pages",Vector3(-1.54,1.408,2.98),Vector3(1.36,1.07,.16)],
        ["library",Vector3(1.54,1.408,2.98),Vector3(1.36,1.07,.16)]]
    for bay in [-1,0,1]:
        var x:float=bay*2.68
        var centre:bool=bay==0
        var sit:String=["reading","lounge","cafe"][bay+1]
        targets.append(["lamp",Vector3(-.519 if centre else x,1.,.402),Vector3(.313,.479,.247)])
        targets.append(["pages" if bay<0 else "library",Vector3(x+(.133 if centre else .095),.786,.731 if centre else 1.135),Vector3(.365,.049,.268)])
        if centre:targets.append(["tea",Vector3(-.303,.828,.661),Vector3(.196,.136,.169)])
        targets.append([sit,Vector3(x,.951,1.177),Vector3(2.431,1.142,1.16),true])
    for target in targets:
        var center:Vector3=target[1]
        var size:Vector3=target[2]
        lounge_targets.append([target[0],AABB(center-size*.5,size),target.size()==4])

func lounge_hit(eye_pos:Vector3,ray:Vector3) -> String:
    var nearest:=6.
    var action:="menu"
    for target in lounge_targets:
        if target[2] and place!=AISLE:continue
        var contact=target[1].intersects_ray(eye_pos,ray)
        if contact!=null and eye_pos.distance_to(contact)<nearest:
            nearest=eye_pos.distance_to(contact)
            action=target[0]
    if action!="menu":return action
    if ray.z<-.01:
        var point:=eye_pos+ray*((-.036-eye_pos.z)/ray.z)
        if absf(point.x)<3.84 and absf(point.y-1.342)<.723:
            pane=Vector2(point.x,point.y)
            return "wipe"
    return "menu"
