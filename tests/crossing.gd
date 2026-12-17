extends SceneTree
## Real distance integration with a fixed clock. No personal saves, device or renderer.
const Line=preload("res://world/line.gd")
const DT=1./30.
var failed:=false

func _initialize() -> void:run.call_deferred()

func check(ok:bool,what:String) -> void:
    if ok:print("PASS ",what)
    else:
        failed=true
        push_error("FAIL "+what)

func run() -> void:
    var track:=Line.new()
    root.add_child(track)
    var count:=get_node_count()
    track.tier=4
    track.distance_m=3.*Line.LAP-1.
    track.metres=Line.LAP-1.
    track.set_region(Line.TOUR)
    var distance:=0.
    var elapsed:=0.
    var max_gain_jump:=0.
    var max_blend_jump:=0.
    var drift:=0.
    var portals:=0
    var on_portal:=false
    var passing:=false
    var raised:=false
    var centre:=false
    var tea:=0
    var laps:=0
    var first:=0.
    var wettest:=0.
    var driest:=1.
    while laps<2 and elapsed<360.:
        var previous:=track.open_water
        var rain:=track.rain_gain
        var at:=track.reach
        distance+=track.advance(DT)
        elapsed+=DT
        drift=maxf(drift,absf(track.reach-fposmod(distance,Line.LENGTH)))
        max_gain_jump=maxf(max_gain_jump,absf(track.rain_gain-rain))
        max_blend_jump=maxf(max_blend_jump,absf(track.open_water-previous))
        wettest=maxf(wettest,track.rain_gain)
        driest=minf(driest,track.rain_gain)
        if track.reach<at:
            laps+=1
            if laps==1:first=elapsed
        if track.passing>.98 and track.reach<300.:passing=true
        if track.flyover.visible and track.street.visible:raised=true
        if absf(track.crossing)<1.:
            if not on_portal:portals+=1
            on_portal=true
        else:on_portal=false
        if absf(track.reach-1070.)<1.:
            centre=track.open_water==1. and track.region==Line.RIVER and track.truss==1. and track.tunnel==0. and not track.street.visible and not track.flyover.visible
        if at<1876. and track.reach>=1876. and track.street.visible:
            var target:float=track.street.mat.get_shader_parameter("bakery")*8.+4.
            if absf(wrapf(target-track.distance_m,-240.,240.))<4.6:tea+=1
    print("Tour seconds %.2f • distance error %.7f m"%[first,drift])
    check(first>150. and first<170. and laps==2,"two unhurried loops")
    check(drift<.0001,"distance and tour phase agree across the 108 km reset")
    check(passing and raised,"approach has opposing train, flyover and wet road")
    check(portals==4 and centre,"two portals per crossing and open water on the central span")
    check(tea==2,"bakery light aligned with the exit on both passes")
    check(driest<.3 and wettest>.99 and max_gain_jump<.003,"drizzle eases and rain recovers")
    check(max_blend_jump<.006,"no one-frame cut in the river transition")
    check(get_node_count()==count,"pooled road, houses and train keep node count constant")
    track.place_tour(1090.)
    track.advance(0.)
    track.set_region(7)
    for i in 150:track.advance(DT)
    check(track.region==6 and track.open_water==0. and track.reach<0.,"a pinned landscape can interrupt a crossing")
    track.set_region(0)
    for i in 150:track.advance(DT)
    track.distance_m=Line.START+1070.
    track.advance(0.)
    check(track.region==Line.RIVER and track.open_water==1.,"Journey also visits the ferry")
    track.tier=0
    track.place_tour(110.)
    track.advance(0.)
    check(not track.flyover.visible and not track.street.visible and track.road.visible,"Battery uses the low-cost street")
    track.free()
    quit(1 if failed else 0)
