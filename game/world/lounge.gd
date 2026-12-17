extends Node3D
## Window bays and chairs share geometry. Only one carriage interior is visible.
const MODEL=preload("res://world/lookout.glb")
const SHADER=preload("res://world/lounge.gdshader")
const TYPES=["Paint","Timber","Deck","Brass","Hide","Cloth","China","Opal","Glow","Cove","Frost","Exit","Poster","Pages","Songbook"]
const BAY=2.68
const RADIO=Vector3(.364,.77,.408)
const LAMP=Vector3(-.519,1.076,.402)
const CUP=Vector3(-.303,.866,.661)
var materials:Dictionary={}
var lit:=-1.
var cup:MeshInstance3D
var sip_time:=3.
func cup_point() -> Vector3:
    return cup.transform*CUP

func sip(dt:float) -> void:
    sip_time=minf(3.,sip_time+dt)
    var amount:=smoothstep(.38,1.41,sip_time)*(1.-smoothstep(1.7,2.93,sip_time))
    var rise:=Vector3(-.067,1.154,1.102)-CUP
    var tilt:=Basis(Vector3.RIGHT,.32*amount*amount)
    cup.transform=Transform3D(tilt,CUP+rise*amount-tilt*CUP)


func assemble(water:ShaderMaterial) -> void:
    var model:=MODEL.instantiate()
    add_child(model)
    for node in model.get_children():
        if not node is MeshInstance3D:continue
        var piece:=node as MeshInstance3D
        for i in piece.mesh.get_surface_count():
            var tag:=piece.mesh.surface_get_material(i).resource_name
            if not materials.has(tag):
                materials[tag]=water if tag.begins_with("Glass") else finish(tag)
            piece.set_surface_override_material(i,materials[tag])
        if node.name==&"Cup":cup=piece
        if node.name==&"Bay":
            for side in [-1,1]:
                var bay:=piece.duplicate() as MeshInstance3D
                model.add_child(bay)
                bay.position.x=side*BAY
        if node.name==&"Chair":
            piece.position=Vector3(0.,0.,1.427)
            for side in [-1,1]:
                for seat in [-1,1]:
                    var chair:=piece.duplicate() as MeshInstance3D
                    model.add_child(chair)
                    chair.position=Vector3(side*BAY+seat*.877,0.,1.076)
                    chair.rotation.y=seat*PI/2.

func finish(tag:String) -> ShaderMaterial:
    var mat:=ShaderMaterial.new()
    mat.shader=SHADER
    var kind:=TYPES.find(tag.get_slice("_",0))
    assert(kind>=0,tag)
    var tint:=Color(tag.get_slice("_",1))
    mat.set_shader_parameter("kind",kind)
    mat.set_shader_parameter("paint",Vector3(tint.r,tint.g,tint.b))
    mat.set_shader_parameter("detail",preload("res://media/surface.png"))
    if kind>=11:mat.set_shader_parameter("print_map",load("res://media/"+TYPES[kind].to_lower()+".png"))
    return mat

func illuminate(power:float) -> void:
    if is_equal_approx(power,lit):return
    lit=power
    for mat in materials.values():mat.set_shader_parameter("power",power)
