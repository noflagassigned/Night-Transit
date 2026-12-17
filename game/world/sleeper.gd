extends Node3D
const Lounge=preload("res://world/lounge.gd")
var lounge:=Lounge.new()
var in_lounge:=false
const CABIN = preload("res://world/sleeper.glb")
const INSIDE = preload("res://world/interior.gdshader")
const TEA = preload("res://world/tea.gdshader")
const OUTSIDE = preload("res://world/landscape.gdshader")
const RAIN = preload("res://world/rain.gdshader")
const GRAIN = preload("res://media/surface.png")
const TYPES = ["Matt", "Wood", "Deck", "Brass", "Metal", "Velvet", "Hem", "Cloth", "Weave",
    "Leather", "Ceramic", "Tea", "Silk", "Glow", "Pilot", "Tuner", "Brand", "Ticket", "Cover", "Grille", "Plate", "", "Unlit",
    "Carpet","Linen","Quilt","Ceiling","Face","Frost","Sconce","HallGlass","Poster","Number","Stamps","Panel"]
const Track=preload("res://world/line.gd")
const OUTSKIRTS=preload("res://media/outskirts.png")
const DIALS=[preload("res://media/tuner.png"),preload("res://media/tuner2.png"),preload("res://media/tuner3.png"),preload("res://media/tuner4.png"),preload("res://media/tuner5.png")]
const VALLEY=preload("res://media/valley.png")
const AO=preload("res://media/underfoot.png")
const RECEIVER=Vector3(.303,.77,.297)
const SHELF=Vector3(.992,.868,2.783)
var objects:Dictionary={}
var door:=0.
var ceiling:=0.
var covers:=0.
var bedside:=0.
var wiped:=0.
var pour_time:=3.
var warmth:=.47
var minutes:=157.
var route:=Track.new()
var tuner: ShaderMaterial
var depth_meshes: Array[MeshInstance3D]=[]
var mats: Dictionary = {}
var layers: Array[ShaderMaterial] = []
var poles: Array[MeshInstance3D] = []
var water: ShaderMaterial
var streams:=preload("res://world/rivulets.gd").new()
var clock := 0.0
var last := Vector3(-1,-1,-1)
var phase := [0.074, 0.50, 0.293]
var pole_phase := 10.0
var bridge: MeshInstance3D
var bridge_x := 297.0

func _ready() -> void:
    add_child(route)
    var model := CABIN.instantiate()
    add_child(model)
    for node in model.get_children():
        if not node is MeshInstance3D: continue
        var m := node as MeshInstance3D
        objects[String(m.name)]=m
        m.extra_cull_margin = 1.6 if m.name in [&"DrapeLeft",&"DrapeRight"] else .3
        for i in m.mesh.get_surface_count():
            var tag := m.mesh.surface_get_material(i).resource_name
            var key:String=tag if m.name!=&"Duvet" else "duvet/"+tag
            if not mats.has(key):
                mats[key] = make_material(tag)
                if m.name==&"Duvet":mats[key].set_shader_parameter("quilt_mesh",true)
            m.set_surface_override_material(i,mats[key])
            if mats[key].shader==OUTSIDE: depth_meshes.append(m)
            if tag.begins_with("Tuner"): tuner=mats[key]
        if m.name == &"Bridge": bridge = m
        if m.name == &"Pole":
            poles.append(m)
            for i in range(2):
                var copy := m.duplicate() as MeshInstance3D
                model.add_child(copy)
                poles.append(copy)

    add_child(lounge)
    lounge.visible=false
    lounge.assemble(water)

func change_room(active:bool) -> void:
    if in_lounge==active:return
    in_lounge=active
    lounge.sip_time=3.
    wiped=0.
    lounge.visible=active
    for id in objects:
        if id not in ["Receiver","Horizon","District","Apartments","Bridge","Pole","Lines"]:
            objects[id].visible=not active
    water.set_shader_parameter("lounge",active)
    for i in layers.size():
        var span:=4. if active else 1.
        layers[i].set_shader_parameter("span",span)
        depth_meshes[i].scale.x=span
    # The route can be hidden when entering from a closed sleeper.
    route.visible=not active
    last=Vector3(-1.,-1.,-1.)

func make_material(tag: String) -> ShaderMaterial:
    var mat := ShaderMaterial.new()
    var type := tag.get_slice("_",0)
    if type == "Glass":
        mat.shader = RAIN
        water = mat
        mat.set_shader_parameter("rivulets",streams.texture)
        mat.set_shader_parameter("residue",preload("res://media/bloom_map.png"))
        mat.set_shader_parameter("return_light",preload("res://media/return_light.png"))
    elif tag=="Tea_402115":
        mat.shader=TEA
    elif type in ["Horizon","District","Apartments"]:
        mat.shader = OUTSIDE
        mat.set_shader_parameter("outskirts",OUTSKIRTS)
        mat.set_shader_parameter("valley",VALLEY)
        mat.set_shader_parameter("living",preload("res://media/living.png"))
        mat.set_shader_parameter("vapour",preload("res://media/weather_map.png"))
        mat.set_shader_parameter("sky_map",preload("res://media/moon_sky.png"))
        mat.set_shader_parameter("harbour",preload("res://media/harbour.png"))
        mat.set_shader_parameter("waterfront",preload("res://media/waterfront.png"))
        mat.set_shader_parameter("alpine",preload("res://media/alpine.png"))
        mat.set_shader_parameter("bank",preload("res://media/far_bank.png"))
        mat.set_shader_parameter("span_map",preload("res://media/span.png"))
        mat.set_shader_parameter("waves",preload("res://media/wave_slopes.png"))
        mat.set_shader_parameter("pines",preload("res://media/firs.png"))
        mat.set_shader_parameter("city",load("res://media/"+type.to_lower()+".png"))
        mat.set_shader_parameter("scale",[1.0,0.91,0.92][layers.size()])
        mat.set_shader_parameter("illumination",[1.03,1.0,0.95][layers.size()])
        layers.append(mat)
    else:
        var kind := TYPES.find(type)
        assert(kind>=0,tag)
        mat.shader = INSIDE
        var color := Color(tag.get_slice("_",1))
        mat.set_shader_parameter("paint",Vector3(color.r,color.g,color.b))
        mat.set_shader_parameter("kind",kind)
        mat.set_shader_parameter("detail",GRAIN)
        mat.set_shader_parameter("finish_map",preload("res://media/finish.png"))
        mat.set_shader_parameter("reflected_bank",preload("res://media/far_bank.png"))
        mat.set_shader_parameter("ground",AO)
        if kind==2:mat.set_shader_parameter("veneer",preload("res://media/walnut.png"))
        mat.set_shader_parameter("light_map",preload("res://media/light_table.png"))
        mat.set_shader_parameter("prop_map",preload("res://media/light_props.png"))
        if kind==30:mat.set_shader_parameter("print_map",preload("res://media/district.png"))
        if kind>=31 and kind<=33:mat.set_shader_parameter("print_map",load("res://media/"+type.to_lower()+".png"))
        if kind>=15 and kind<=20:
            mat.set_shader_parameter("print_map",load("res://media/"+type.to_lower()+".png"))
    return mat

func quality(tier:int) -> void:
    route.tier=tier
    water.set_shader_parameter("tier",tier)
    for mat in mats.values():
        if mat.shader==INSIDE:mat.set_shader_parameter("ultra",tier>=4)
    for layer in layers:
        layer.set_shader_parameter("economy",tier==0)
        layer.set_shader_parameter("ultra",tier>=4)

func tune(channel:int) -> void:
    tuner.set_shader_parameter("print_map",DIALS[channel])

func tick(dt:float) -> float:
    clock=fmod(clock+dt,3600.)
    var step:=route.advance(dt)
    for i in 3:
        phase[i]=fposmod(phase[i]+step/[3080.,923.,367.4][i],1.)
    pole_phase=fposmod(pole_phase+step,42.)
    return step

func move(delta:float, lamp:float, curtain:float, rain:float, radio:float, spill:=1.) -> void:
    # Bounded phases preserve local precision on long rides. All planes share train speed.
    tick(delta)
    if in_lounge:
        curtain=0.
        lounge.illuminate(lamp)
    var see_out:=curtain<.9997
    if route.visible!=see_out:
        route.visible=see_out
        objects.Lines.visible=see_out
        objects.Pane.visible=see_out and not in_lounge
        for pole in poles:pole.visible=see_out
    var sky=route.weather
    var events=route.events
    RenderingServer.global_shader_parameter_set("atmosphere",Vector4(sky.state.y,sky.state.z,sky.snow,sky.pavement))
    RenderingServer.global_shader_parameter_set("encounter",events.positions())
    RenderingServer.global_shader_parameter_set("service",events.variation())
    RenderingServer.global_shader_parameter_set("cabin_light",Vector4(events.tram_gain*spill,sky.water,rain,route.speed))
    if see_out and route.tier>0 and rain>.01:
        streams.advance(delta,rain)
        water.set_shader_parameter("wind",route.speed*.0056)
    if see_out:
        route.platform.weather(sky.pavement)
        if route.street.visible:route.street.mat.set_shader_parameter("rainfall",sky.pavement)
    water.set_shader_parameter("clock",clock)
    water.set_shader_parameter("intensity",maxf(rain,sky.water))
    water.set_shader_parameter("distance_m",route.metres)
    RenderingServer.global_shader_parameter_set("travel_light",
        Vector4(route.light*spill,route.sweep,route.tunnel,route.passing*spill))
    # Animate roof vents from the ride clock so a paused view is stable.
    RenderingServer.global_shader_parameter_set("outside_state",
        Vector4(route.open_water*spill,.5+(route.river_m-1070.)/4300.,route.light*spill,fmod(clock,1.5)*TAU/1.5))
    for i in layers.size():
        var visible_city:=route.travel.x==0. or route.travel.y==0.
        if route.travel.y==9. and route.travel.z>=1.95:visible_city=false
        depth_meshes[i].visible=see_out and (i==0 or visible_city)
        layers[i].set_shader_parameter("offset",phase[i])
        if route.travel.x==9. or route.travel.y==9.:
            layers[i].set_shader_parameter("metre",route.river_m)
        if route.travel.x>=10. or route.travel.y>=10.:
            layers[i].set_shader_parameter("run_m",fposmod(route.distance_m,3600.))
        if route.travel.x>=9. or route.travel.y>=9. or route.travel.x==6. or route.travel.y==6.:
            layers[i].set_shader_parameter("tide",clock/36.)
        layers[i].set_shader_parameter("travel",route.travel)
        layers[i].set_shader_parameter("station_phase",route.station_phase)
        layers[i].set_shader_parameter("tree_phase",phase[2])
    bridge_x=route.crossing
    bridge.visible=see_out and absf(bridge_x)<69.
    bridge.position=Vector3(bridge_x,1.32,-6.7)
    for i in poles.size():
        poles[i].position=Vector3((i-1)*42.-pole_phase+21.,1.3,-9.2)
    var state := Vector3(lamp,curtain,radio)
    if not last.is_equal_approx(state):
        last = state
        for mat in mats.values():
            if mat.shader==OUTSIDE: continue
            mat.set_shader_parameter("power",lamp)
            if mat.shader!=TEA:mat.set_shader_parameter("dial",radio)
            if mat.shader!=RAIN:mat.set_shader_parameter("draw",curtain)

func point() -> Vector3:
    if in_lounge:return Lounge.RADIO
    return RECEIVER.lerp(SHELF,bedside)

func wipe(at:Vector2) -> void:
    wiped=1.
    water.set_shader_parameter("wipe_at",at)

func furnishings(dt:float, settings:Dictionary, blanket:bool, snap:=false) -> void:
    if in_lounge:lounge.sip(dt)
    var delay:=10. if snap else dt
    door=move_toward(door,float(settings.door),delay*.78)
    ceiling=move_toward(ceiling,float(settings.ceiling),delay*1.75)
    covers=move_toward(covers,float(blanket),delay*.86)
    bedside=move_toward(bedside,float(settings.bedside),delay*.77)
    wiped=move_toward(wiped,0.,dt*(.012+.031*settings.rain))
    water.set_shader_parameter("wiped",wiped)
    var slide:=smoothstep(0.,1.,door)
    objects.Door.position=Vector3(.462*slide,0,-.079)
    var t:=smoothstep(0.,1.,bedside)
    var offset:=RECEIVER.lerp(SHELF,t)+Vector3(-.21,.48,0.)*sin(PI*t)
    if in_lounge:
        t=0.
        offset=Lounge.RADIO
    var turn:=Basis(Vector3.UP,-1.88*t)
    objects.Receiver.transform=Transform3D(turn,offset-turn*RECEIVER)
    minutes=fmod(minutes+dt/60.,1440.)
    for id in ["Hour","Minute"]:
        var rot:=Basis(Vector3.UP,-PI/2.)*Basis(Vector3.BACK,-TAU*minutes/(60. if id=="Minute" else 720.))
        objects[id].transform=Transform3D(rot,Vector3(1.274 if id=="Minute" else 1.279,1.352,2.205))
    pour_time=minf(3.,pour_time+dt)
    var filling:=smoothstep(.0,.67,pour_time)*(1.-smoothstep(2.03,2.74,pour_time))
    var tilt:=Basis(Vector3.BACK,-1.78*filling)
    var mouth:=Vector3(-.495,1.061,.602).lerp(Vector3(-.286,1.094,.457),filling)
    mouth.y+=.206*sin(filling*PI)
    objects.Flask.transform=Transform3D(tilt,mouth-tilt*Vector3(0.,.291,0.))
    objects.Pour.visible=not in_lounge and pour_time>.652 and pour_time<2.088
    objects.Pour.position=Vector3(-.286,.883,.457)
    objects.Pour.scale=Vector3(1,.209,1)
    warmth=1. if objects.Pour.visible else move_toward(warmth,.13,dt*.0024)
    RenderingServer.global_shader_parameter_set("room",Vector4(ceiling,slide,t,smoothstep(0.,1.,covers)))
    RenderingServer.global_shader_parameter_set("optics",Vector4(settings.reflect,settings.mist,phase[2],filling))
