extends RefCounted
## Rain hitting the roof, water left on glass and wet ground have independent
## lifetimes. The old rainfall slider always returns to manual control.
enum { MANUAL, AUTO, DRIZZLE, HEAVY, AFTER, FOG, CLEAR, SNOW }
const NAMES=["Manual","Automatic","Midnight Drizzle","Heavy Rain","After the Rain","Coastal Fog","Clear Moonlight","Snowfall"]
# rain, low mist, cloud cover, snow
const PROFILES=[Vector4.ZERO,Vector4.ZERO,Vector4(.34,.23,.48,0.),
    Vector4(1.,.35,.98,0.),Vector4(0.,.16,.28,0.),
    Vector4(0.,.93,.65,0.),Vector4.ZERO,Vector4(0.,.38,.83,.92)]
const SEQUENCE=[DRIZZLE,HEAVY,AFTER,CLEAR,FOG,DRIZZLE,AFTER,FOG,CLEAR,SNOW,FOG,DRIZZLE]
const SECONDS=[113.,126.,104.,184.,112.,156.,120.,105.,165.,158.,146.,119.]
var state:=Vector4(.68,.04,.16,0.)
var water:=.68
var pavement:=.77
var index:=0
var elapsed:=0.
var snow:float:
    get:return state.w

func aim(mode:int,slider:float,gain:float) -> Vector4:
    if mode==MANUAL:return Vector4(slider*gain,.058*slider,.24*slider,0.)
    return PROFILES[SEQUENCE[index] if mode==AUTO else mode]

func start(mode:int,slider:float) -> void:
    state=aim(mode,slider,1.)
    water=state.x
    pavement=minf(1.,state.x*1.36)
    if mode==AFTER or mode==FOG:
        water=.39 if mode==AFTER else .135
        pavement=.88 if mode==AFTER else .44

func advance(dt:float,mode:int,slider:float,gain:float) -> float:
    if mode==AUTO:
        elapsed+=dt
        while elapsed>=SECONDS[index]:
            elapsed-=SECONDS[index]
            index=(index+1)%SEQUENCE.size()
    var target:=aim(mode,slider,gain)
    var rate:=.023 if mode==AUTO else .086
    state.x=move_toward(state.x,target.x,dt*(.55 if mode==MANUAL else rate))
    state.y=move_toward(state.y,target.y,dt*rate*.82)
    state.z=move_toward(state.z,target.z,dt*rate)
    state.w=move_toward(state.w,target.w,dt*rate)
    # A pinned after-rain view holds a residual sheen. An automatic clearing
    # dries entirely, with a slow falloff once precipitation stops.
    var beads:=maxf(state.x,.36 if mode==AFTER else .11*state.y)
    var street:=maxf(minf(1.,state.x*1.48),.87 if mode==AFTER else .44*state.y)
    water=move_toward(water,beads,dt*(.19 if water<beads else .011))
    pavement=move_toward(pavement,street,dt*(.094 if pavement<street else .0064))
    return state.x
