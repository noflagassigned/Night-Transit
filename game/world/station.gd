extends Node3D
## A fixed pool of identical bays. The animated movement is one transform
## and two end caps, even when the player stays at Station indefinitely.
const PITCH:=11.75 # 40 bays per 470 m backdrop
const RADIUS:=6
const SHADER=preload("res://world/station.gdshader")
var pieces:Array[Transform3D]=[]
var swatches:Array[Color]=[]
var shader:=ShaderMaterial.new()
var bays:Array[MultiMeshInstance3D]=[]
var phase:=0.
var strength:=0.
var wet:=-1.
var front:=-80.
var rear:=-80.
var serving:=false

func part(at:Vector3,size:Vector3,paint:Color,material:=0,tilt:=0.) -> void:
    pieces.append(Transform3D(Basis(Vector3.BACK,tilt).scaled_local(size),at))
    swatches.append(Color(paint.r,paint.g,paint.b,material*.2))

func _ready() -> void:
    var steel:=Color("394751")
    var trim:=Color("65726f")
    var deep:=Color("15242b")
    var edge:=Color("ac8050")
    var half:=PITCH*.5
    # Rain-slick stone platform, fascia, roof, rolled eaves and channels.
    part(Vector3(0,-.52,-10.8),Vector3(PITCH,.66,13.6),steel,1)
    part(Vector3(0,-.31,-3.98),Vector3(PITCH,.099,.11),trim)
    part(Vector3(0,-.89,-4.09),Vector3(PITCH,.76,.11),deep)
    part(Vector3(0,3.82,-8.4),Vector3(PITCH,.13,7.48),deep,2)
    for z in [-4.72,-5.04,-7.1,-9.87,-11.9]:
        part(Vector3(0,3.62,z),Vector3(PITCH,.29,.166),steel)
        part(Vector3(0,3.496,z),Vector3(PITCH,.029,.224),trim)
    part(Vector3(0,3.68,-4.612),Vector3(PITCH,.044,.035),edge)
    # Paired diagonal braces, a painted iron column, shoe and rain pipe.
    part(Vector3(half,1.58,-8.6),Vector3(.193,3.62,.24),steel)
    part(Vector3(half+.158,1.58,-8.67),Vector3(.061,3.62,.066),trim)
    for y in [-.028,.21,.93,2.66,3.26]:
        part(Vector3(half,y,-8.6),Vector3(.29,.062,.32),edge if y==.93 else trim)
    part(Vector3(half,-.01,-8.6),Vector3(.32,.37,.34),deep)
    part(Vector3(half,3.354,-8.42),Vector3(.24,.241,7.2),steel)
    for side in [-1.,1.]:
        part(Vector3(half+side*.716,2.94,-8.6),Vector3(1.86,.112,.14),steel,0,side*.67)
        part(Vector3(half+side*.716,2.905,-8.513),Vector3(1.86,.027,.023),trim,0,side*.67)
        part(Vector3(side*.82,3.35,-6.69),Vector3(.034,.78,.041),steel)
    # Suspended glass lamp. The brightest spot lies at the centre of a bay.
    part(Vector3(0,3.061,-6.69),Vector3(2.22,.145,.47),steel)
    part(Vector3(0,2.945,-6.69),Vector3(2.076,.086,.327),Color("ffdaa1"),3)
    part(Vector3(0,2.898,-6.521),Vector3(2.11,.017,.025),edge)
    # A slatted seat towards the rear. Clear gaps between it and the supports.
    for j in 3:
        part(Vector3(2.75,.459+j*.148,-10.43),Vector3(2.63,.113,.06),edge)
        part(Vector3(2.75,.308,-10.296+j*.168),Vector3(2.63,.058,.136),edge)
    for x in [1.69,3.81]:
        part(Vector3(x,.296,-10.49),Vector3(.069,.98,.086),steel)
        part(Vector3(x,.059,-10.05),Vector3(.082,.49,.083),steel)
        part(Vector3(x,.264,-10.22),Vector3(.084,.074,.661),trim)
    var bundle:=MultiMesh.new()
    bundle.transform_format=MultiMesh.TRANSFORM_3D
    bundle.use_custom_data=true
    bundle.mesh=BoxMesh.new()
    bundle.instance_count=pieces.size()
    for i in pieces.size():
        bundle.set_instance_transform(i,pieces[i])
        bundle.set_instance_custom_data(i,swatches[i])
    shader.shader=SHADER
    shader.set_shader_parameter("texture_map",preload("res://media/surface.png"))
    shader.set_shader_parameter("pitch",PITCH)
    for i in range(-RADIUS,RADIUS+1):
        var bay:=MultiMeshInstance3D.new()
        bay.multimesh=bundle
        bay.material_override=shader
        bay.position.x=i*PITCH
        add_child(bay)
        bays.append(bay)
    pieces.clear()
    swatches.clear()
    visible=false

func weather(rain:float) -> void:
    if not visible or wet==rain:return
    wet=rain
    shader.set_shader_parameter("rain",rain)

func place(distance_along:float,travel:Vector4,enabled:bool,step:float) -> void:
    # Wait until the distant station begins to show before the leading
    # canopy bay enters. Negative blend still belongs to the previous vista.
    var arriving:=travel.y==8. and travel.z>.12
    var present:=travel.x==8. and (travel.y==8. or travel.z<.21)
    var active:=enabled and (present or arriving)
    if not enabled:
        front=-80.
        rear=-80.
    elif active and not serving:
        front=-80. if present else 15.
        rear=80.
    elif serving and not active:
        rear=12.
    serving=active
    # Advance the two ends in metres. Using the panorama crossfade as a
    # position would cause whole spans to pop in during a manual change.
    front=maxf(-80.,front-step)
    if not serving:rear=maxf(-80.,rear-step)
    visible=serving or rear> -13.
    strength=(1.-smoothstep(-5.,6.,front))*smoothstep(-6.,5.,rear)
    if not visible:return
    phase=fposmod(distance_along+PITCH*.5,PITCH)-PITCH*.5
    position.x=-phase
    shader.set_shader_parameter("phase",phase)
    for bay in bays:
        var x:=bay.position.x-phase
        bay.visible=x>=front and x<=rear
