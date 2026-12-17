extends SceneTree
## Fast queue checks without audio playback, global RNG or player save data.
const Sound=preload("res://sound.gd")
const Shuffle=preload("res://shuffle.gd")
var failures:=0

func expect(ok:bool,title:String) -> void:
    if ok:print("PASS ",title)
    else:
        failures+=1
        push_error("FAIL "+title)

func _initialize() -> void:
    var pools:=Sound.CATALOG.duplicate()
    pools.append_array([Sound.OVERNIGHT,Sound.LATE,Sound.MOONLIGHT,Sound.WINDOWS,Sound.CROSSING,Sound.LIVING])
    for i in pools.size():
        var pool:Array=pools[i]
        var original:=pool.duplicate()
        var q:=Shuffle.new(pool,pool[0])
        q.rng.seed=23700+i
        q.reset(pool,pool[0])
        var first:=q.order.duplicate()
        var good:=true
        for cycle in 100:
            var seen:=[q.order[0]]
            for index in range(1,pool.size()):
                var id:=q.step(1)
                if id not in pool or id in seen:good=false
                seen.append(id)
                q.select(pool,id)
            var last:=q.order[-1] as int
            var next:=q.step(1)
            if next==last or q.step(-1)!=last or q.step(1)!=next:good=false
        expect(good and original==pool and first!=q.order,"100 complete rounds, boundary and rewind in pool %d"%i)
    var picks:=Shuffle.new(Sound.MOONLIGHT,24,Sound.MOONLIGHT)
    picks.select(Sound.MOONLIGHT,29)
    picks.select(Sound.MOONLIGHT,24)
    expect(picks.step(1)==26 and picks.step(-1)==24,"direct selection and replay retain the unplayed tracks")
    for broken in [[],[24,24,24,24,24,24],[24,26,28,25,27,5],"bad data"]:
        var repaired:=Shuffle.new(Sound.MOONLIGHT,27,broken)
        expect(repaired.valid(repaired.order) and repaired.order[0]==27,"recover invalid saved queue with current song first")
    var one:=Shuffle.new([7],7)
    expect(one.step(1)==7 and one.step(-1)==7,"one recording is safe in either direction")
    quit(1 if failures else 0)
