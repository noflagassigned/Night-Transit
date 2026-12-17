extends SceneTree
## Deterministic simulation checks. Run with --headless and no user preferences.
const Rain=preload("res://world/rivulets.gd")
const Route=preload("res://world/line.gd")
var failures:=0

func expect(ok:bool,title:String) -> void:
    if ok:print("PASS ",title)
    else:
        failures+=1
        push_error("FAIL "+title)

func _initialize() -> void:run.call_deferred()

func run() -> void:
    var a:=Rain.new()
    var b:=Rain.new()
    var handle:=a.texture.get_rid()
    for i in 600:
        a.advance(1./30.,.79)
        b.advance(1./60.,.79)
        b.advance(1./60.,.79)
    expect(a.steps==1200 and a.state.get_data()==b.state.get_data(),"same drops at 30 and 60 Hz")
    expect(a.merges>Rain.LANES,"falls actually gather pinned beads")
    var stable:=true
    for i in Rain.LANES:
        var v:=a.state.get_pixel(i,0)
        stable=stable and v.r<=Rain.HEIGHT and v.r>=-.281 and v.g>0. and v.g<.008 and v.b>v.r and v.a>0.
    expect(stable and a.state.get_data_size()==1024 and a.texture.get_rid()==handle,"bounded pane and reusable 1 KiB map")
    a.advance(3600.,0.)
    expect(a.steps==1200,"no rain work on dry glass")
    a.advance(3600.,1.)
    expect(a.steps<=1206,"no catch-up burst after suspension")
    a.state.set_pixel(0,0,Color(.322,.003,.325,.004))
    a.velocity[0]=.05
    a.integrate(.7)
    var drop:=a.state.get_pixel(0,0)
    expect(drop.g>.00449 and drop.g<.00451,"joined water volume")
    expect(drop.b>.39 and a.velocity[0]>.06,"larger drop accelerates and clears the contact")
    var route:=Route.new()
    root.add_child(route)
    route.set_region(9)
    route.change=1.
    route.station_phase=.25
    route.advance(0.)
    var canopy:=route.platform
    var beam:=route.light
    expect(canopy.visible and absf(route.sweep)<.001 and beam>.8,"passing light peaks under a suspended lamp")
    route.station_phase+=canopy.PITCH*.499/470.
    route.advance(0.)
    expect(route.light<.001 and route.sweep>3.,"dark between lamps")
    route.station_phase+=canopy.PITCH*.501/470.
    route.advance(0.)
    expect(is_equal_approx(beam,route.light) and absf(canopy.position.x)<.001,"bay repeats without a seam")
    var count:=get_node_count()
    for i in 2000:route.advance(.1)
    expect(count==get_node_count() and absf(canopy.phase)<=canopy.PITCH*.5,"fixed platform pool across phase wraps")
    route.tier=0
    route.advance(.1)
    expect(not canopy.visible and canopy.strength==0.,"battery keeps the original station backdrop")
    route.tier=1
    route.set_region(7)
    for i in 60:route.advance(.1)
    expect(not canopy.visible and route.region==6,"station clears when the coast is pinned")
    route.set_region(9)
    var previous:=0.
    var fixed:=true
    for i in 120:
        var distance:=route.advance(.04)
        if i>0 and canopy.front> -79. and previous> -79.:
            fixed=fixed and absf(canopy.front-previous+distance)<.0001
        previous=canopy.front
    expect(fixed and canopy.visible and canopy.strength==1.,"platform entrance follows distance through a manual change")
    route.forced=0
    route.distance_m=114.
    route.metres=114.
    route.advance(.04)
    var balcony=route.balconies[3]
    expect(route.blocks[3].visible and balcony.visible and balcony.multimesh.visible_instance_count==54,"nine storeys of pooled balconies at 108 m")
    # Enter the first natural station from the city. A roof in front of
    # the unblended city blocked the top of the window from the bed.
    for i in 70:route.advance(.1)
    route.distance_m=route.SEGMENT*4.+510.
    route.metres=route.distance_m
    var clear:=true
    while route.metres<route.SEGMENT*4.+560.:
        route.advance(.04)
        clear=clear and not canopy.visible
    expect(clear,"city remains open until the station backdrop starts")
    while route.metres<route.SEGMENT*4.+604.:route.advance(.04)
    expect(canopy.visible and canopy.strength==1.,"canopy reaches the seat before the station midpoint")
    route.distance_m=108.
    route.set_region(0)
    route.change=1.
    route.road_height=1.
    route.material_ids.fill(-1)
    route.advance(0.)
    var street=route.street
    var mesh=street.multimesh
    expect(street.visible and not route.road.visible and mesh.instance_count==street.index,"one full instancing batch on detailed street")
    expect(route.roofs[3].multimesh!=null and route.roofs[3].position.y>14.,"roof kit follows recycled apartment height")
    route.tier=0
    route.advance(.016)
    expect(not street.visible and route.road.visible and not route.blocks[3].visible,"Battery skips street geometry and close blocks")
    route.tier=1
    for i in 1200:route.advance(.1)
    expect(get_node_count()==count and mesh==street.multimesh,"street, roofs and traffic reuse fixed pools")
    route.queue_free()
    quit(1 if failures else 0)
