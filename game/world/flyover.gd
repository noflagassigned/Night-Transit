extends MultiMeshInstance3D
## A single rigid pool with two rows of traffic on a raised road.
## The two ramps descend below the embankment outside the urban approach.
const SHADER=preload("res://world/flyover.gdshader")
var shader:=ShaderMaterial.new()
var pieces:Array[Transform3D]=[]
var colors:Array[Color]=[]

func box(kind:int,x:float,y:float,z:float,w:float,h:float,d:float,slot:int=0,angle:float=0.) -> void:
    var basis:=Basis(Vector3.BACK,angle)*Basis.from_scale(Vector3(w,h,d))
    pieces.append(Transform3D(basis,Vector3(x,y,z)))
    colors.append(Color(kind/16.,slot/16.,0.,1.))

func _init() -> void:
    # Short deck pieces follow the profile, long rails share end vertices.
    for i in 12:
        var x:=i*30.+15.
        for j in 3:
            box(0,x+j*10.-10.,-.32,-24.,10.,.64,5.92)
            box(1,x+j*10.-10.,.25,-21.05,10.,.51,.23)
            box(2,x+j*10.-10.,.64,-21.05,10.,.064,.087)
        box(3,x,-4.08,-24.,1.15,7.19,2.)
        box(3,x,-.84,-24.,2.68,.65,4.72)
        box(4,x,3.56,-26.5,.105,7.11,.134)
        box(4,x+1.,7.06,-26.5,2.02,.093,.125)
        box(5,x+2.,6.92,-26.5,.71,.21,.44)
        for j in 6:
            var a:=float(j)/6.
            var b:=a+1./6.
            var y:=6.45-4.*a*(1.-a)
            var slope:=(6.45-4.*b*(1.-b)-y)*.2
            box(6,x+2.5+j*5.,y+slope*2.5,-26.5,5.1,.049,.05,0,atan(slope))
    for i in 14:
        var z:=-22.64 if i<7 else -25.18
        var width:=3.92+i%3*.26
        box(7,0.,.65,z,width,.79,1.84,i)
        box(8,-.17,1.23,z,2.61,.65,1.71,i)
        for end in [-1,1]:
            box(9,1.24*end,.38,z+.81,.59,.59,.26,i)
            box(10 if end==1 else 11,width*.49*end,.7,z+.91,.23,.17,.14,i)
    multimesh=MultiMesh.new()
    multimesh.transform_format=MultiMesh.TRANSFORM_3D
    multimesh.use_custom_data=true
    multimesh.mesh=BoxMesh.new()
    multimesh.instance_count=pieces.size()
    for i in pieces.size():
        multimesh.set_instance_transform(i,pieces[i])
        multimesh.set_instance_custom_data(i,colors[i])
    multimesh.custom_aabb=AABB(Vector3(-4.,-31.,-28.),Vector3(400.,41.,9.))
    pieces.clear()
    colors.clear()
    shader.shader=SHADER
    material_override=shader
    visible=false

func place(metres:float,time:float,tier:int) -> void:
    visible=metres>=0. and metres<411. and tier>0
    if not visible:return
    position.x=-metres
    shader.set_shader_parameter("advance",metres)
    shader.set_shader_parameter("flow",time/5.)
    shader.set_shader_parameter("ultra",tier>=4)
