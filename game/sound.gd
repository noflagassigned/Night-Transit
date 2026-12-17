extends Node
# Only the active programme is bound to the receiver. Routes and mixer keep
# working during playback and tuning. The room never depends on network I/O.
const BANDS=["Night Transit","Distant Cities","After Closing","Office Hours","Night Weather"]
const FM=["91.4","102.5","106.9","97.8","89.2"]
const TITLES=["Last Light","Copper Lines","Empty Platform","Estuary","Ferry Wake",
    "Islands","Velvet Hour","Clean Linen","Long Weekend",
    "Green Signal","Halogen","Shoals","Cirrus","Laundry at Dawn","The Terrace",
    "Sodium Blue","Last Tram","Relay","Tideline","Reservoir","Snow on Glass",
    "Corner Booth","Sugar Paper","Half a Waltz",
    "Arc Lamps","Silk Circuit","Moon Ladder","Still Fjord","Night Porter","Blue Porcelain",
    "Concrete Rain","The Last Passenger","Antenna Gardens","Beyond the Reservoir","Coffee at 02:37","The Empty Restaurant",
    "The Long Crossing","Peripheral Roads","Lights Beneath the Water","Antenna in the Mist","Table for One","The Bakery Upstairs",
    "The Sleeping District","Last Service","The Inland Sea","Soundings","Beneath the Awning","The Blue Cupboard",
    "Carbon Copy","Lobby Aquarium","Closing Ledger","Tea Break","Desk Fan","Night Audit",
    "Wet Timetable","Pooled Light","Airshaft","Blue Distance","Weatherglass","Cedar Room",
    "Breakwater","Eaves","Low Cloud","First Flakes","Rain Shadow","Clearing"]
const FILES=["last_light","copper","platform","estuary","ferry","islands","velvet","linen","weekend",
    "signal","halogen","shoals","cirrus","linenroom","terrace","sodium","last_tram","relay","tideline",
    "reservoir","snowglass","booth","sugar","half_waltz",
    "arc_lamps","silk_circuit","moon_ladder","still_fjord","night_porter","blue_porcelain",
    "concrete_rain","last_passenger","antenna_gardens","beyond_reservoir","coffee_0237","empty_restaurant",
    "long_crossing","peripheral_roads","beneath_water","aircraft_lights","table_for_one","bakery_upstairs",
    "district","last_service","inland","soundings","awning","cupboard","carbon_copy","aquarium","closing_ledger","tea_break","desk_fan","night_audit",
    "wet_timetable","pooled_light","airshaft","blue_distance","weatherglass","cedar_room","breakwater","eaves","low_cloud","first_flakes","rain_shadow","clearing"]
# The persistent favourite mask indexes FILES. Append new IDs, never renumber.
const CATALOG=[[0,1,2,9,10,15,16,17,24,25,30,31,36,37,42,43],[3,4,5,11,12,18,19,20,26,27,32,33,38,39,44,45],[6,7,8,13,14,21,22,23,28,29,34,35,40,41,46,47],[48,49,50,51,52,53],[54,55,56,57,58,59,60,61,62,63,64,65]]
const EARLIER=[3,9,21,32,36,48,11,24,0,14,44,18,30,40,49,16,28,8,42,12,38,1,50,34,26,22,45,4,37,10,51,13,33,27,46,20,2,41,52,7,19,31,43,25,15,6,53,39,5,17,47,35,29,23]
const OVERNIGHT=[3,9,21,32,54,36,48,11,24,0,14,57,44,18,30,40,49,16,55,28,8,42,12,38,58,1,50,34,26,22,56,45,4,37,10,51,13,60,33,27,46,20,2,63,41,52,7,19,31,59,43,25,15,6,53,61,39,5,17,62,47,35,64,29,23,65]
const LATE=[15,18,21,16,19,22,17,20,23]
const MOONLIGHT=[24,26,28,25,27,29]
const WINDOWS=[30,32,34,31,33,35]
const Shuffle=preload("res://shuffle.gd")
const STATION=0
const ALL=1
const LATE_SET=2
const MOON_SET=3
const WINDOWS_SET=4
const CROSSING_SET=5
const CROSSING=[36,38,40,37,39,41]
const LIVING=[42,44,48,46,49,43,50,45,51,47,52,53]
const LIVING_SET=6
const COLLECTIONS={LIVING_SET:LIVING,LATE_SET:LATE,MOON_SET:MOONLIGHT,WINDOWS_SET:WINDOWS,CROSSING_SET:CROSSING}
const FX={"tea":preload("res://media/tea.ogg"),"door":preload("res://media/slide.ogg"),
    "step":preload("res://media/step.ogg"),"cloth":preload("res://media/cloth.ogg")}
var action:=AudioStreamPlayer.new()
var pan:=AudioEffectPanner.new()
var playlist:=STATION
var shuffle:Shuffle
var lean:=0.
var distance_gain:=1.
var private_mix:=1.
var lounge_mix:=0.
var roof_level:=0.
var hall_level:=0.
var open:=0.
var foot:=0
var silent:=true
var narration:=0.
var street_level:=0.
var surfaces:=Vector3.ZERO
var shelter:=0.
var resonance:=0.
var train_wake:=0.
var echo:=AudioEffectReverb.new()

static func saved(options:Dictionary,id:int) -> bool:
    if id<EARLIER.size():return (options.stars & (1<<id))!=0
    return FILES[id] in options.get("saved_tracks",[])

static func band_of(id:int) -> int:
    for band in CATALOG.size():
        if CATALOG[band].has(id):return band
    return 0

static func programme(id:int,mode:int) -> Array:
    if mode==ALL:return OVERNIGHT
    if mode in COLLECTIONS:return COLLECTIONS[mode]
    return CATALOG[band_of(id)]

func set_shuffle(enabled:bool,id:int,saved:Variant=null) -> void:
    shuffle=Shuffle.new(programme(id,playlist),id,saved) if enabled else null
    # Restore a valid 5.4–5.6 queue. Preserve the heard prefix and the
    # pending order, inserting only new recordings after the current one.
    if not enabled or not (saved is Array) or id not in saved:return
    var cutoff:=0
    if playlist==ALL and saved.size() in [42,54]:cutoff=saved.size()
    if playlist==STATION and saved.size()==14 and id<42:cutoff=42
    if cutoff==0:return
    var prior:=shuffle.source.filter(func(item):return item<cutoff)
    if id not in prior or not Shuffle.new(prior,id).valid(saved):return
    shuffle.order=saved.duplicate()
    shuffle.cursor=shuffle.order.find(id)
    for extra in shuffle.source:
        if extra>=cutoff:
            shuffle.order.insert(shuffle.rng.randi_range(shuffle.cursor+1,shuffle.order.size()),extra)

func change_playlist(mode:int) -> int:
    playlist=mode
    var pool:=programme(wanted,mode)
    if not shuffle:return pool[0] if mode in COLLECTIONS else wanted
    var id:=wanted
    if not pool.has(id):id=pool[shuffle.rng.randi_range(0,pool.size()-1)]
    shuffle.reset(pool,id)
    return id

func next_piece(way:int) -> int:
    if shuffle:return shuffle.step(way)
    var order:=programme(wanted,playlist)
    return order[posmod(order.find(wanted)+way,order.size())]

const BEDS=[preload("res://media/rails.ogg"),preload("res://media/rain.ogg"),
    preload("res://media/carriage.ogg"),preload("res://media/passage.ogg"),preload("res://media/tuning.ogg"),
    preload("res://media/roof.ogg"),preload("res://media/corridor.ogg"),preload("res://media/street.ogg"),
    preload("res://media/shore.ogg"),preload("res://media/suspension.ogg"),preload("res://media/canopy.ogg")]
var voices:Array[AudioStreamPlayer]=[]
var track:=-1
var wanted:=0
var levels:=Vector3.ZERO
var room_levels:=Vector3.ZERO
var remaining:=0.
var pending:={}
var fade_in:=0.
var slots:=[0,3,6,48,54]
signal programme_changed(id:int)

func _ready() -> void:
    add_child(action)
    if AudioServer.get_bus_index("Receiver")<0:
        AudioServer.add_bus()
        var bus:=AudioServer.bus_count-1
        AudioServer.set_bus_name(bus,"Receiver")
        AudioServer.add_bus_effect(bus,pan)
    # Wheels get their own damped return. Music, controls and speech never
    # pass through this bus. Reuse the bus if a test restarts the scene.
    var wheels:=AudioServer.get_bus_index("Wheel return")
    if wheels<0:
        AudioServer.add_bus()
        wheels=AudioServer.bus_count-1
        AudioServer.set_bus_name(wheels,"Wheel return")
        AudioServer.add_bus_effect(wheels,echo)
    else:echo=AudioServer.get_bus_effect(wheels,0)
    echo.room_size=.59
    echo.damping=.74
    echo.wet=0.
    echo.dry=1.
    for i in BEDS.size()+1:
        var voice:=AudioStreamPlayer.new()
        voice.volume_db=-80
        add_child(voice)
        voices.append(voice)
        if i==0:voice.bus="Receiver"
        if i in [1,10]:voice.bus="Wheel return"
        if i>0:
            voice.stream=BEDS[i-1]
            voice.play()
    voices[0].finished.connect(advance)

func advance() -> void:
    if track==wanted:
        request(next_piece(1))

func request(id:int) -> void:
    wanted=clampi(id,0,FILES.size()-1)
    if shuffle:shuffle.select(programme(wanted,playlist),wanted)
    slots[band_of(wanted)]=wanted
    if track!=wanted:
        if not OS.has_feature("web") and track>=0:
            var path:="res://media/%s.ogg"%FILES[wanted]
            if not pending.has(path) and ResourceLoader.load_threaded_request(path)==OK:pending[path]=true
        remaining=.47 if track>=0 else 0.
        if track<0: play_track()

func play_track() -> void:
    var path:="res://media/%s.ogg"%FILES[wanted]
    var programme:AudioStreamOggVorbis
    if pending.has(path):
        if ResourceLoader.load_threaded_get_status(path)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:return
        programme=ResourceLoader.load_threaded_get(path)
        pending.erase(path)
    else:programme=load(path)
    if programme==null: return
    voices[0].stop()
    voices[0].volume_db=-80
    levels.x=0.
    voices[0].stream=programme
    voices[0].play()
    track=wanted
    fade_in=0.
    programme_changed.emit(track)

func mix_to(dt:float, settings:Dictionary, wetness:float, drawn:float, tuned:float,
        fade:float, route:Node3D, sleeping:bool) -> void:
    if track<0: return
    silent=sleeping or fade<=.05 or settings.cabin<.01
    playlist=settings.playlist
    action.volume_db=linear_to_db(maxf(.0001,.18*settings.cabin*fade*(0. if sleeping else 1.)))
    if not pending.is_empty():
        for path in pending.keys():
            if path!="res://media/%s.ogg"%FILES[wanted] and ResourceLoader.load_threaded_get_status(path)!=ResourceLoader.THREAD_LOAD_IN_PROGRESS:
                ResourceLoader.load_threaded_get(path)
                pending.erase(path)
    var gain:=tuned
    var static_level:=0.
    if wanted!=track:
        remaining=maxf(0.,remaining-dt)
        gain*=smoothstep(.16,.47,remaining)
        static_level=.14*(1.-gain)*tuned
        if remaining==0.: play_track()
    fade_in=minf(1.,fade_in+dt*1.4)
    gain*=smoothstep(0.,1.,fade_in)
    var speed:=float(route.speed)/13.2
    var passby:=float(route.passing)
    var tube:=float(route.tunnel)
    var bridge:=float(route.truss)
    # Ease the acoustics independently of graphics quality and silhouettes.
    var station:=1. if route.region==8 and not sleeping else 0.
    var urban:=1. if route.region in [0,1,4,8,10,12] and not sleeping else 0.
    var slow:=1.-exp(-1.34*dt)
    shelter=lerpf(shelter,station,slow)
    train_wake=lerpf(train_wake,0. if sleeping else passby,1.-exp(-2.4*dt))
    resonance=lerpf(resonance,0. if sleeping else minf(1.,tube+.42*bridge),slow)
    echo.wet=.226*resonance
    echo.dry=1.-.104*resonance
    voices[3].pitch_scale=1.-.105*train_wake
    voices[1].pitch_scale=(.82+.18*speed)*(1.-.043*bridge)
    var target:=Vector3(float(settings.music)*.67*gain*distance_gain, float(settings.rails)*.57,
        float(settings.rain_sound)*wetness*(1.-.39*drawn)*.492)
    var air:=float(settings.cabin)
    target.y*=1.-.09*lounge_mix
    target.z*=(1.+.088*lounge_mix)*(1.-.25*shelter-.15*resonance)
    var street_target:=.093*air*urban*(1.-.86*drawn)*(1.-tube)*fade*private_mix
    street_level=lerpf(street_level,street_target,1.-exp(-dt*2.))
    var texture:=Vector3(.24*air,.34*air*maxf(passby,.63*tube+.37*bridge),static_level*float(settings.music))
    if sleeping:
        texture=Vector3.ZERO
        target*=.74
    target*=private_mix
    var roof_target:=wetness*float(settings.rain_sound)*.224*private_mix*fade
    roof_target*=1.-.81*shelter-.15*resonance
    var outside:float=air*fade*(1.-tube)*(1.-.79*drawn)*private_mix
    var shore:float=1. if route.region in [6,9,11] else 0.
    var damp:float=1.-.47*route.weather.snow
    var texture_target:=Vector3(shore*.084*outside,
        (.069+.040*bridge+.018*train_wake)*air*fade*private_mix,
        (.041+.068*shelter)*wetness*float(settings.rain_sound)*fade*(1.-.76*resonance))
    surfaces=surfaces.lerp(Vector3.ZERO if sleeping else texture_target,1.-exp(-dt*1.74))
    voices[10].pitch_scale=clampf(.63+.37*speed,.69,1.24)
    var hall_target:=(.026+.194*open+.082*lounge_mix)*air*fade if not sleeping else 0.
    roof_level=lerpf(roof_level,roof_target,1.-exp(-dt*4.))
    hall_level=lerpf(hall_level,hall_target,1.-exp(-dt*4.))
    levels=levels.lerp(target*fade,1.-exp(-dt*8.))
    room_levels=room_levels.lerp(texture*fade,1.-exp(-dt*5.))
    for i in voices.size():
        var v:float
        if i<3:v=levels[i]
        elif i<6:v=room_levels[i-3]
        elif i==6:v=roof_level
        elif i==7:v=hall_level
        elif i==8:v=street_level*damp*(.84+.16*route.events.tram_gain)
        else:v=surfaces[i-9]*damp
        # Ease the radio and passing trains under speech. Keep rain in the mix.
        v*=1.-narration*(.79 if i==0 else (.69 if i in [4,5] else .34))
        var pause:=v<.0001 and (i>=4 or (sleeping and fade==0.))
        if voices[i].stream_paused!=pause:voices[i].stream_paused=pause
        voices[i].volume_db=linear_to_db(maxf(.0001,v))


func spatial(dt:float,cam:Camera3D,cabin,in_bed:bool,sleeping:bool) -> void:
    var source:Vector3=cabin.point()-cam.position
    var pan_target:=0. if sleeping else source.normalized().dot(cam.basis.x)*.65
    var smooth:=1.-exp(-5.*dt)
    lean=lerpf(lean,pan_target,smooth)
    pan.pan=lean
    var dest:=1. if sleeping else clampf(1.13-.154*source.length(),.54,1.)
    distance_gain=lerpf(distance_gain,dest,smooth)
    private_mix=lerpf(private_mix,.79 if in_bed else 1.,smooth)
    lounge_mix=lerpf(lounge_mix,float(cabin.in_lounge),smooth)
    open=0. if cabin.in_lounge else cabin.door

func play_effect(id:String) -> void:
    if silent or (id=="step" and action.playing):return
    foot+=1
    action.stream=FX[id]
    action.pitch_scale=(.935 if foot%2 else 1.062) if id=="step" else 1.
    action.play()
