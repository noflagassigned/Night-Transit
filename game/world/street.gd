extends MultiMeshInstance3D
## One instanced street. Shopfronts, lane markings and their reflections use
## the same distance and the two lanes move independently of the train.
const Events=preload("res://world/encounters.gd")
const SURFACE=preload("res://world/street.gdshader")
const FRONTS=preload("res://media/fronts.png")
var mat:=ShaderMaterial.new()
var index:=0

func part(kind:int,center:Vector3,extent:Vector3,slot:int=0) -> void:
    multimesh.set_instance_transform(index,Transform3D(Basis.from_scale(extent),center))
    multimesh.set_instance_custom_data(index,Color(kind/16.,slot/16.,0.,1.))
    index+=1

func _init() -> void:
    multimesh=MultiMesh.new()
    multimesh.transform_format=MultiMesh.TRANSFORM_3D
    multimesh.use_custom_data=true
    multimesh.mesh=BoxMesh.new()
    multimesh.instance_count=7+8*6+10*3
    multimesh.custom_aabb=AABB(Vector3(-108.,-4.25,-35.),Vector3(216.,13.,21.))
    mat.shader=SURFACE
    mat.set_shader_parameter("fronts",FRONTS)
    mat.set_shader_parameter("arcades",preload("res://media/arcades.png"))
    material_override=mat
    part(0,Vector3(0.,-.10,-23.5),Vector3(216.,.20,17.))
    part(1,Vector3(0.,1.81,-33.),Vector3(216.,3.62,2.))
    part(2,Vector3(0.,.076,-30.8),Vector3(216.,.152,2.4))
    part(2,Vector3(0.,3.65,-32.7),Vector3(216.,.18,2.95))
    part(10,Vector3(0.,-1.8,-16.),Vector3(216.,4.8,.44))
    part(11,Vector3(0.,.60,-16.),Vector3(216.,.135,.52))
    part(11,Vector3(0.,.91,-16.),Vector3(216.,.077,.13))
    for i in 8:
        var z:=-22. if i<4 else -26.45
        var length:=3.84+.27*(i%3)
        part(3,Vector3(0.,.57,z),Vector3(length,.75,1.79),i)
        part(4,Vector3(0.,1.17,z),Vector3(2.43,.57,1.64),i)
        for end in [-1,1]:
            part(5 if end==1 else 6,Vector3(end*length*.48,.63,z+.86),Vector3(.22,.18,.19),i)
            part(7,Vector3(end*1.18,.30,z+.8),Vector3(.59,.58,.28),i)
    for i in 10:
        part(8,Vector3(0.,2.45,-29.78),Vector3(.084,4.8,.084),i)
        part(8,Vector3(0.,4.87,-29.15),Vector3(.091,.095,1.35),i)
        part(9,Vector3(0.,4.76,-28.46),Vector3(.64,.15,.42),i)

func move(metres:float,time:float,height:float,industry:bool,district:float,bakery_at:float) -> void:
    mat.set_shader_parameter("district",district)
    mat.set_shader_parameter("bakery",floorf(fposmod(bakery_at,480.)/8.) if bakery_at>=0. else -1.)
    position.y=-4.84-11.*(1.-smoothstep(0.,1.,height))
    mat.set_shader_parameter("road_y",position.y)
    mat.set_shader_parameter("distance_x",fposmod(metres,480.))
    mat.set_shader_parameter("traffic",Vector2(Events.lane(time/5.,false),Events.lane(time/5.,true)))
    mat.set_shader_parameter("industry",industry)
