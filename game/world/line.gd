extends Node3D
## Everything moves in the local frame of the seat. Distant plates and nearby
## structures use one distance integrator; no geometry is allocated on a lap.
const BLOCK=preload("res://world/blocks.gdshader")
const SIGHT=preload("res://world/lineside.gdshader")
const LIVERY=preload("res://media/passing.png")
const Balcony=preload("res://world/balconies.gd")
const ROOMS=preload("res://media/homes.png")
const SILLS=preload("res://media/sills.png")
const Roof=preload("res://world/roofs.gd")
var roofs:Array[Roof]=[]
var flyover:=preload("res://world/flyover.gd").new()
var street:=preload("res://world/street.gd").new()
const REGIONS=["Residential","Industrial","Fields","Riverside","City","Forest","Coast","Mountains","Station","The Long Crossing","Sleeping District","Inland Sea","Last Tram"]
const SEGMENT:=720.
const LAP:=36000.
const RIVER:=9
const TOUR:=10
const START:=SEGMENT*2.
const LENGTH:=SEGMENT*3.
var tour_start:=0.
var instant_layout:=false
var river_m:=0.
var reach:=-1.
var open_water:=0.
var rain_gain:=1.
var weather:=preload("res://world/weather.gd").new()
var events:=preload("res://world/encounters.gd").new()

func phase_at(distance:float) -> float:
    if forced==TOUR:return fposmod(distance-tour_start,LENGTH)
    if forced!=0:return -1.
    var local:=fposmod(distance,LAP)-START
    return local if local>=0. and local<LENGTH else -1.

func river_blend(m:float) -> float:
    return clampf(minf((m-464.)/138.,(1666.-m)/142.),-1.,2.)

func place_tour(distance:float) -> void:
    # Direct seek for the isolated comparison scene and offline studies.
    forced=TOUR
    change=1.
    tour_start=0.
    instant_layout=true
    distance_m=distance
    metres=distance
    material_ids.fill(-1)
    road_height=1. if river_blend(distance)<-.64 else 0.
    platform.place(0.,Vector4.ZERO,false,0.)

var itinerary: Array[int]=[0,1,2,3,4]
var encounters: Array[float]=[]
var station_phase:=.18

func plan() -> void:
    # Branches are geographically plausible, with 50 stretches before wrapping.
    var choices:=[[1,4,2,8],[0,3,4,6],[0,3,5,7],[2,4,6,8],[0,1,3,8],
        [2,3,7],[3,5,8,1],[2,5,6],[0,1,4,6]]
    var rng:=RandomNumberGenerator.new()
    rng.seed=23703
    var seen:={}
    for i in 9:seen[i]=itinerary.count(i)
    var phrases:={str(itinerary.slice(0,5)):true}
    while itinerary.size()<50:
        var pick:=-1
        var highest:=-1000.
        for option in choices[itinerary.back()]:
            if option==0 and itinerary.size()==49:continue
            var phrase:=itinerary.slice(-4)
            phrase.append(option)
            # Prefer unvisited terrain, avoid a recent neighbour and reject
            # a familiar sequence even when it appeared several miles back.
            var rank:=rng.randf()*1.47-float(seen[option])
            if seen[option]==0:rank+=5.
            if itinerary.slice(-3).has(option):rank-=4.
            if phrases.has(str(phrase)):rank-=100.
            if rank>highest:
                highest=rank
                pick=option
        itinerary.append(pick)
        seen[pick]+=1
        phrases[str(itinerary.slice(-5))]=true
    # Keep the original seed, opening, river and platform timings intact.
    for start in [10,24,39]:
        for i in range(start,start+3):
            itinerary[i]=10 if start==10 else (11 if start==24 else 12)
    for i in 50:
        encounters.append(184. if i==0 else (rng.randf_range(134.,494.) if rng.randf()<.36 and itinerary[i]!=8 else -500.))
var blocks: Array[MeshInstance3D]=[]
var balconies:Array[Balcony]=[]
var material_ids: Array[int]=[]
var cars: MeshInstance3D
var road: MeshInstance3D
var platform:=preload("res://world/station.gd").new()
var distance_m:=0.
var metres:=0.
var plate_phase:=.51
var travel:=Vector4(0,0,-1,.27)
var speed:=13.8
var region:=0
var forced:=0
var from_region:=0
var destination:=0
var change:=1.
var tunnel:=0.
var passing:=0.
var truss:=0.
var light:=0.
var sweep:=0.
var traffic_time:=0.
var tier:=1
var crossing:=0.
var road_height:=1.

func board(width: float, height: float, train: bool) -> MeshInstance3D:
    var item:=MeshInstance3D.new()
    var plane:=QuadMesh.new()
    plane.size=Vector2(width,height)
    item.mesh=plane
    var mat:=ShaderMaterial.new()
    mat.shader=SIGHT
    mat.set_shader_parameter("train",train)
    mat.set_shader_parameter("livery",LIVERY)
    item.material_override=mat
    add_child(item)
    return item

func _ready() -> void:
    plan()
    add_child(platform)
    add_child(street)
    add_child(flyover)
    for i in 8:
        var item:=MeshInstance3D.new()
        var cube:=BoxMesh.new()
        item.mesh=cube
        var shader:=ShaderMaterial.new()
        shader.shader=BLOCK
        shader.set_shader_parameter("rooms",ROOMS)
        shader.set_shader_parameter("sills",SILLS)
        item.material_override=shader
        add_child(item)
        var balcony:=Balcony.new()
        item.add_child(balcony)
        balconies.append(balcony)
        var roof:=Roof.new()
        item.add_child(roof)
        roofs.append(roof)
        blocks.append(item)
        material_ids.append(-1)
    cars=board(66.,4.43,true)
    road=board(160.,7.22,false)
    road.position=Vector3(0.,-8.44,-27.)

func set_region(which:int) -> void:
    if forced==which: return
    forced=which
    from_region=region
    if forced==TOUR:tour_start=distance_m
    var at:=phase_at(distance_m)
    destination=forced-1 if forced>0 else itinerary[int(metres/SEGMENT)]
    if at>=0.:destination=RIVER if river_blend(at)>.5 else 0
    change=0.

func advance(dt:float) -> float:
    var stretch:=int(metres/SEGMENT)
    var target_speed:=13.2+2.6*sin(metres*TAU/3790.)-1.2*cos(metres*TAU/900.)
    if reach>=0.:target_speed=13.9-.84*sin(PI*reach/LENGTH)
    elif region==8:target_speed=5.7
    elif region==7:target_speed=10.4
    speed=move_toward(speed,target_speed,dt*.41)
    var step:=dt*speed
    distance_m=fposmod(distance_m+step,LAP*3.)
    metres=fposmod(distance_m,LAP)
    plate_phase=fposmod(plate_phase+step/1430.,1.)
    station_phase=fposmod(station_phase+step/470.,1.)
    stretch=int(metres/SEGMENT)
    var here:=itinerary[stretch]
    var next:=itinerary[(stretch+1)%50]
    var blend:=clampf((fposmod(metres,SEGMENT)-560.)/88.,-1.,2.)
    reach=phase_at(distance_m)
    if reach>=0.:river_m=reach
    if forced==0 and stretch==1:next=0
    if change<1.:
        change=minf(1.,change+dt*.28)
        here=from_region
        next=destination
        blend=change*3.-1.
    elif reach>=0.:
        here=0
        if forced==TOUR or reach<1940.:
            next=RIVER
            blend=river_blend(reach)
    elif forced>0:
        here=forced-1
        next=here
        blend=-1.
    region=next if blend>.5 else here
    events.advance(dt,step,region)
    travel=Vector4(here,next,blend,plate_phase)
    open_water=0.
    if next==RIVER:open_water=smoothstep(0.,1.,blend)
    if here==RIVER:open_water=1.-smoothstep(0.,1.,blend)
    if next==11 or here==11:
        var sea:=smoothstep(0.,1.,blend)
        open_water=1. if here==next else (sea if next==11 else 1.-sea)
    var drizzle:=.64+.36*cos(TAU*clampf((reach-60.)/1980.,0.,1.))
    rain_gain=move_toward(rain_gain,drizzle if reach>=0. else 1.,.075*dt)
    traffic_time=fposmod(traffic_time+dt*.063,5.)
    # Changes are eased over tens of metres to avoid sudden luminance jumps.
    var local:=fmod(metres,SEGMENT)
    var tube_at:=(628. if stretch==1 else (220.+float(stretch*73%200) if itinerary[stretch]==7 else -400.))
    var long_tube:=50. if itinerary[stretch]==7 else 0.
    tunnel=1.-smoothstep(33.+long_tube,79.+long_tube,absf(local-tube_at))
    var bridge_at:=(213. if stretch==3 else (147.+float(stretch*131%258) if itinerary[stretch]==3 else -400.))
    crossing=clampf(bridge_at-local,-120.,120.)
    truss=1.-smoothstep(23.,54.,absf(crossing))
    var relative:=local-encounters[stretch]
    if reach>=0.:
        # Leave the middle span open. Two short portals bracket the ferry.
        tunnel=0.
        crossing=clampf((678. if reach<1050. else 1473.)-reach,-120.,120.)
        truss=smoothstep(492.,593.,reach)*(1.-smoothstep(1500.,1620.,reach))
        relative=reach-264.
    passing=1.-smoothstep(18.,58.,absf(relative*1.32))
    cars.position=Vector3(-relative*1.32,.31,-10.)
    cars.visible=absf(relative)<73.
    var lamps:=fposmod(distance_m+45.,140.)
    sweep=(lamps-70.)/23.
    light=(1.-smoothstep(.54,1.95,absf(sweep)))*(1.-tunnel)*(.16 if region==2 else .85)
    if region==11:light*=.28
    if open_water>0. and (here==RIVER or next==RIVER):
        sweep=lerpf(sweep,(fposmod(river_m+36.,84.)-42.)/17.,open_water)
        light=lerpf(light,.54*(1.-smoothstep(.31,1.64,absf(sweep))),open_water)
    if here==8 or next==8 or platform.visible:
        platform.place(station_phase*470.,travel,tier>0,step)
        if platform.strength>0.:
            var beam:=platform.phase/1.78
            var intensity:=(1.-smoothstep(.0,2.91,absf(beam)))*.87*(1.-tunnel)
            sweep=lerpf(sweep,beam,platform.strength)
            light=lerpf(light,intensity,platform.strength)
    var urban:=region==0 or region==4 or region==1 or region==10
    var target:=1. if urban and change>=1. and (here==next or blend<-.64 or blend>1.64) else 0.
    road_height=move_toward(road_height,target,dt*.3)
    road.position.y=-12.25+4.*smoothstep(0.,1.,road_height)
    flyover.place(reach,traffic_time,tier)
    street.visible=tier>0 and road_height>0.
    if street.visible:
        var detail:=1. if tier>=4 and region!=1 else smoothstep(2.,62.,reach)*(1.-smoothstep(2080.,2159.,reach))
        # Anchor the light to this particular pass, including the second
        # loop of a pinned crossing (2160 m is not a multiple of 480 m).
        var bakery:=fposmod(distance_m+(1876.-reach),480.) if absf(reach-1876.)<145. else -1.
        street.move(distance_m,traffic_time,road_height,region==1,detail,bakery)
    road.visible=tier==0 and road_height>0.
    if road.visible:
        road.material_override.set_shader_parameter("transit",fposmod(distance_m/160.,1.))
        road.material_override.set_shader_parameter("traffic",traffic_time)
    update_blocks()
    instant_layout=false
    return step

func update_blocks() -> void:
    var stride:=36.
    var idx:=int(distance_m/stride)
    for i in blocks.size():
        var offset:=i-3
        var id:=posmod(idx+offset,3000)
        var x:=float(offset)*stride-fposmod(distance_m,stride)
        var block:=blocks[id%8]
        var section:=fposmod(id*stride,LAP)
        var place:=itinerary[int(section/SEGMENT)] if forced==0 else forced-1
        var segment_at:=phase_at(id*stride)
        if segment_at>=0.:place=0 if segment_at<395. or segment_at>1736. else RIVER
        var seed:=posmod(id*7919+287,1103)
        var urban:=place in [0,1,4,10] and (segment_at>=0. or forced!=0 or fmod(section,SEGMENT)<531.)
        # Keep the current street in frame through a manual landscape change.
        # Newly selected blocks enter from off screen only.
        if absf(x)<91. and material_ids[id%8]>=0 and material_ids[id%8]%3000==id:
            block.position.x=x
            block.visible=tier>0
            continue
        var density:=0 if place==10 else (3 if segment_at>=0. or tier>=4 else (2 if place==4 else 1))
        var enabled:=urban and tier>0 and seed%5<=density and absf(x)<137. and (forced==0 or x>=91. or (forced==TOUR and instant_layout))
        block.visible=enabled
        if not enabled:
            material_ids[id%8]=-1
            continue
        # Regenerate only on a recycled pool slot, far outside the seat's frustum.
        var material_id:=id+place*3000
        var floors:=2+seed%4 if place==1 else 3+seed%7
        var width:=float(12+seed%14)
        var depth:=float(39+seed%22)
        if material_ids[id%8]!=material_id:
            material_ids[id%8]=material_id
            block.mesh.size=Vector3(width,3.32*floors,10.)
            roofs[id%8].place(width,floors,seed,place==1)
            balconies[id%8].facade(width,floors,place!=1 and fposmod(seed*.137*1.777,1.)>.46)
            block.material_override.set_shader_parameter("seed",float(seed)*.137)
            block.material_override.set_shader_parameter("units",Vector2(int(width/3.25),floors))
            block.material_override.set_shader_parameter("haze",depth*.004)
            block.material_override.set_shader_parameter("industrial",1. if place==1 else 0.)
        block.position=Vector3(x,1.66*floors-13.,-depth)
