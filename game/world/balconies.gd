extends MultiMeshInstance3D
## One draw per close residential facade. Reuse up to nine floors without
## creating geometry as new buildings pass. All depth is in metres.
const SHADER=preload("res://world/balcony.gdshader")
const LEVELS:=9
const PARTS:=6

func _init() -> void:
    multimesh=MultiMesh.new()
    multimesh.transform_format=MultiMesh.TRANSFORM_3D
    multimesh.use_custom_data=true
    multimesh.mesh=BoxMesh.new()
    multimesh.instance_count=LEVELS*PARTS
    var shader:=ShaderMaterial.new()
    shader.shader=SHADER
    material_override=shader
    for floor_id in LEVELS:
        var start:=floor_id*PARTS
        var y:=-floor_id*3.32-2.82
        section(start,Vector3(0.,y,5.69),Vector3(.996,.154,1.41),.62)
        section(start+1,Vector3(0.,y+.47,6.295),Vector3(.991,.70,.079),.35)
        section(start+2,Vector3(0.,y+1.,6.304),Vector3(.998,.069,.103),.93)
        section(start+3,Vector3(-.492,y+.55,5.67),Vector3(.011,1.,1.30),.47)
        section(start+4,Vector3(.492,y+.55,5.67),Vector3(.011,1.,1.30),.47)
        section(start+5,Vector3(0.,y+.58,6.31),Vector3(.007,1.,.091),.56)
    visible=false

func section(index:int,at:Vector3,size:Vector3,light:float) -> void:
    multimesh.set_instance_transform(index,Transform3D(Basis.from_scale(size),at))
    multimesh.set_instance_custom_data(index,Color(light,0.,0.,1.))

func facade(width:float,floors:int,enabled:bool) -> void:
    visible=enabled
    if not enabled:return
    position.y=1.66*floors
    scale.x=width
    multimesh.visible_instance_count=floors*PARTS
