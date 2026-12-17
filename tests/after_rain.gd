extends SceneTree
## Synthetic settings only. No access to an existing player profile.
const Weather=preload("res://world/weather.gd")
const Sound=preload("res://sound.gd")
const Events=preload("res://world/encounters.gd")
var failures:=0

func expect(ok:bool,note:String) -> void:
    if ok:print("PASS ",note)
    else:
        failures+=1
        push_error("FAIL "+note)

func _initialize() -> void:
    run.call_deferred()

func run() -> void:
    var path:="user://upgrade-test-%s.cfg"%Time.get_ticks_usec()
    var seat=load("res://night.tscn").instantiate()
    seat.test_mode=true
    root.add_child(seat)
    await process_frame
    seat.set_process(false)
    seat.fresh_radio()
    expect(seat.settings.shuffle and seat.settings.playlist==Sound.ALL and seat.sound.shuffle.valid(Sound.OVERNIGHT),"new radio shuffles 66 tracks")
    var cfg:=ConfigFile.new()
    cfg.set_value("seat","rain",.31)
    cfg.set_value("seat","quality",3)
    cfg.set_value("seat","stars",1|(1<<41))
    cfg.set_value("seat","track",24)
    cfg.save(path)
    seat.read_settings(path)
    expect(seat.settings.weather==0 and seat.settings.rain==.31 and seat.settings.quality==3,"old picture and manual rain retained")
    expect(not seat.settings.shuffle and not seat.sound.shuffle and seat.settings.playlist==0,"explicit or implicit legacy shuffle off retained")
    cfg.set_value("seat","shuffle",true)
    for length in [14,42,54]:
        var prior:Array=Sound.CATALOG[0].slice(0,14) if length==14 else range(length)
        prior.reverse()
        cfg.set_value("radio","order",prior)
        cfg.set_value("seat","playlist",Sound.STATION if length==14 else Sound.ALL)
        cfg.set_value("seat","stars",1|(1<<(53 if length==54 else 41)))
        cfg.save(path)
        seat.read_settings(path)
        var queue=seat.sound.shuffle
        var prefix:=prior.slice(0,prior.find(24)+1)
        expect(queue.valid(queue.order) and queue.order.slice(0,queue.cursor+1)==prefix and
            queue.order.filter(func(item):return item in prior)==prior,"migrate %d songs without replaying the heard prefix"%length)
    seat.panel.open("library")
    for i in [54,62,63,64,65]:
        seat.panel.cursor=Vector2i(4,i-54)
        seat.command("star")
    seat.panel.open("")
    seat.select_track(65)
    var order:Array=seat.sound.shuffle.order.duplicate()
    seat.settings.weather=Weather.FOG
    expect(seat.write_settings(path),"write extended catalogue")
    seat.read_settings(path)
    var ids:=[]
    for i in 66:
        if Sound.saved(seat.settings,i):ids.append(i)
    expect(ids==[0,53,54,62,63,64,65] and seat.settings.stars==(1|(1<<53)),"old favourites and new stars coexist across bit 63")
    expect(seat.settings.track==65 and seat.settings.band==4 and seat.sound.shuffle.order==order and seat.settings.weather==Weather.FOG,"fifth station, queue, track and weather restore")
    seat.cycle("favorites",1)
    expect(seat.settings.track==0,"last favourite wraps to first")
    seat.cycle("favorites",-1)
    expect(seat.settings.track==65,"first favourite wraps to last")
    seat.adjust("rain",.42)
    expect(seat.settings.weather==Weather.MANUAL,"rain slider overrides weather")
    DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
    var sky:=Weather.new()
    sky.start(Weather.HEAVY,0.)
    for i in 140:sky.advance(.1,Weather.AFTER,0.,1.)
    expect(sky.state.x==0. and sky.pavement>sky.water and sky.water>.55,"rain stops first, followed by glass then road")
    for i in 1800:sky.advance(.1,Weather.CLEAR,0.,1.)
    expect(sky.water==0. and sky.pavement==0.,"clear moonlight dries the road")
    var modes:={}
    var stable:=true
    for i in 3600:
        var before:=sky.state
        sky.advance(1.,Weather.AUTO,0.,1.)
        modes[Weather.SEQUENCE[sky.index]]=true
        if sky.state.distance_to(before)>.047 or sky.water>1. or sky.pavement>1.:stable=false
    expect(modes.size()==6 and stable,"one synthetic hour of smooth weather changes")
    var route:=Events.new()
    var paints:={}
    for i in 36000:
        route.advance(.1,1.38,12)
        paints[route.paint]=true
    expect(route.tram_count>10 and route.ferry_count>10 and paints.size()==3,"repeated tram and ferry encounters vary over a synthetic hour")
    expect(Events.lane(.4,false)==Events.lane(.42,false) and Events.lane(.5,false)>Events.lane(.42,false),"cars stop and move away")
    seat.set_process(true)
    await create_timer(.7).timeout
    expect(seat.sound.track==65 and seat.sound.pending.is_empty(),"play the last track and drain previous loads")
    seat.command("quit")
    if failures:quit(1)
