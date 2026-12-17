extends RefCounted
## One travelling lens and a succession of pinned beads per narrow path.
## The pane shader bends these paths gently in the slipstream.
const LANES:=64
const STEP:=1./60.
const HEIGHT:=1.42
var state:=Image.create(LANES,1,false,Image.FORMAT_RGBAF)
var texture:ImageTexture
var velocity:=PackedFloat32Array()
var random:=RandomNumberGenerator.new()
var elapsed:=0.
var merges:=0
var steps:=0

func _init() -> void:
    random.seed=237509
    velocity.resize(LANES)
    for i in LANES:state.set_pixel(i,0,spawn(i,random.randf_range(-.12,HEIGHT)))
    texture=ImageTexture.create_from_image(state)

func spawn(i:int,y:float) -> Color:
    velocity[i]=random.randf_range(.006,.068)
    return Color(y,random.randf_range(.0024,.0046),y+random.randf_range(.042,.208),random.randf_range(.0015,.0038))

func integrate(rain:float) -> void:
    steps+=1
    for i in LANES:
        var bead:=state.get_pixel(i,0)
        # Water volume scales with radius cubed. Adhesion holds the smallest
        # drops up until enough water has collected to overcome it.
        bead.g+=STEP*(.00013+.00046*rain)
        var speed:=.009+.196*smoothstep(.0029,.0067,bead.g)
        velocity[i]=lerpf(velocity[i],speed,.062)
        bead.r+=STEP*velocity[i]*(.57+.51*rain)
        if bead.r>HEIGHT:
            bead=spawn(i,random.randf_range(-.28,-.026))
        elif bead.r+bead.g*1.24+bead.a>=bead.b:
            merges+=1
            var volume:=bead.g*bead.g*bead.g+bead.a*bead.a*bead.a
            bead.g=minf(.0074,pow(volume,1./3.))
            velocity[i]+=.036
            bead.b=bead.r+random.randf_range(.075,.277)
            bead.a=random.randf_range(.0015,.0044)
        state.set_pixel(i,0,bead)

func advance(delta:float,rain:float) -> void:
    if rain<=.01:return
    # Ignore time spent suspended. At most one 1 KiB upload per frame.
    elapsed+=minf(delta,.1)
    if elapsed<STEP:return
    while elapsed>=STEP:
        elapsed-=STEP
        integrate(rain)
    texture.update(state)
