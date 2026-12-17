extends RefCounted
## Vehicle centres in view slopes. Choose the next interval and livery only
## outside the view, including the wide three-bay observation carriage.
var rng:=RandomNumberGenerator.new()
var tram:=-2.63
var ferry:=-3.44
var beacon:=-5.3
var aircraft:=-1.68
var tram_speed:=5.8
var ferry_speed:=-2.3
var paint:=0
var floor_height:=.123
var aircraft_alt:=.198
var tram_gain:=0.
var seconds:=0.
var tram_count:=0
var ferry_count:=0

func _init() -> void:
    rng.seed=2375701

func advance(dt:float,step:float,region:int) -> void:
    seconds=fposmod(seconds+dt,3600.)
    tram+=(step+tram_speed*dt)/97.
    ferry+=(step+ferry_speed*dt)/188.
    beacon+=step/271.
    aircraft+=dt*.022
    if tram>4.:
        tram-=rng.randf_range(8.5,17.1)
        tram_speed=rng.randf_range(-3.5,8.8)
        paint=(paint+rng.randi_range(1,2))%3
        tram_count+=1
    if ferry>4.:
        ferry-=rng.randf_range(8.6,14.2)
        ferry_speed=rng.randf_range(-3.4,4.7)
        floor_height=rng.randf_range(.094,.162)
        ferry_count+=1
    if aircraft>4.:
        aircraft-=rng.randf_range(8.5,13.)
        aircraft_alt=rng.randf_range(.139,.338)
    if beacon>4.:beacon-=rng.randf_range(9.,17.)
    tram_gain=1.-smoothstep(.22,1.44,absf(tram)) if region==12 else 0.

func positions() -> Vector4:
    return Vector4(tram,ferry,beacon,aircraft)

func variation() -> Vector4:
    return Vector4(float(paint),floor_height,aircraft_alt,seconds/3600.)

# Brake, dwell and accelerate at a cross street every 160 metres.
# One calculation per lane per frame covers the car meshes and reflections.
static func lane(time:float,reverse:bool) -> float:
    var phase:=fposmod(time*(3. if reverse else 2.)+(.67 if reverse else .21),1.)
    var p:=clampf((phase-.12)/.88,0.,1.)
    var dist:=(p-.5*sin(TAU*p)/PI)*160.
    return 126.-dist if reverse else 112.+dist
