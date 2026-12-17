extends MultiMeshInstance3D
## Combine vents, parapet, rooftop aerials and water towers into a single draw.
## Every recycled block shares one of six immutable rooftop meshes.
const SHADER=preload("res://world/balcony.gdshader")
static var kits:Array[MultiMesh]=[]
var pieces:Array[Transform3D]=[]
var shades:Array[float]=[]

func piece(x:float,y:float,z:float,w:float,h:float,d:float,tone:float=.51,angle:float=0.) -> void:
    var basis:=Basis(Vector3.FORWARD,angle)*Basis.from_scale(Vector3(w,h,d))
    pieces.append(Transform3D(basis,Vector3(x,y,z)))
    shades.append(tone)

func build(id:int) -> MultiMesh:
    pieces.clear()
    shades.clear()
    piece(0.,.14,0.,12.13,.28,10.15,.72)
    piece(0.,.35,4.89,12.,.14,.15,.93)
    piece(-2.9,1.3,-.4,3.,2.6,4.)
    piece(-2.9,2.62,-.4,3.23,.15,4.2,.85)
    piece(-.4,.58,2.1,4.9,.63,1.2)
    for i in 3:
        piece(-2.+i*1.25,.58,2.1,.09,.72,1.26,.85)
    if id%3==0:
        for i in [-1,1]:
            piece(3.+i*.87,1.06,1.,.13,2.1,.13)
            piece(3.,1.,1.,.08,2.6,.1,.4,i*.79)
        for level in [2.,4.29]:
            piece(3.,level,1.,2.89,.12,2.82,.72)
        for i in 5:
            var angle:=i*PI/5.
            pieces.append(Transform3D(Basis(Vector3.UP,angle)*Basis.from_scale(Vector3(2.69,2.2,.86)),Vector3(3.,3.15,1.)))
            shades.append(.4+i*.05)
        piece(3.,4.5,1.,1.9,.35,1.8)
    elif id%3==1:
        for i in 3:
            piece(2.+i,1.01,1.,.77,1.88,.97,.37)
            piece(2.+i,1.96,1.,.82,.14,1.,.86)
    else:
        piece(3.,1.,-1.,4.,1.91,2.,.38)
        for i in 5:piece(3.,.76+i*.2,.01,3.58,.066,.07,.83)
        for x in [2.14,3.8]:piece(x,1.05,.16,1.46,1.46,.095,1.4)
    if id>=3:
        for i in 2:
            piece(.05+i*.89,3.,-3.,.61,6.,.63)
            for j in 3:piece(.05+i*.89,5.9-.66*j,-3.,.68,.23,.68,.88)
    else:
        piece(-3.4,4.1,.4,.068,3.6,.082,.74)
        for i in 3:
            piece(-3.4,5.71-i*.36,.4,1.42-i*.14,.058,.13,.85)
        piece(-4.4,1.88,3.6,.051,3.6,.082)
    var mesh:=MultiMesh.new()
    mesh.transform_format=MultiMesh.TRANSFORM_3D
    mesh.use_custom_data=true
    mesh.mesh=BoxMesh.new()
    mesh.instance_count=pieces.size()
    for i in pieces.size():
        mesh.set_instance_transform(i,pieces[i])
        mesh.set_instance_custom_data(i,Color(minf(1.,shades[i]),1. if shades[i]>1. else 0.,0.,1.))
    return mesh

func _init() -> void:
    if kits.is_empty():
        for i in 6:kits.append(build(i))
        pieces.clear()
        shades.clear()
    var shader:=ShaderMaterial.new()
    shader.shader=SHADER
    material_override=shader

func place(width:float,floors:int,id:int,factory:bool) -> void:
    multimesh=kits[id%3+(3 if factory else 0)]
    scale.x=width/12.
    position.y=1.66*floors
