extends RefCounted
## A Deck can report a single movement as a physical pad, a virtual pad
## and a keyboard event. Give them one edge and one repeat clock.
const PAD={JOY_BUTTON_DPAD_UP:"up",JOY_BUTTON_DPAD_DOWN:"down",
    JOY_BUTTON_DPAD_LEFT:"left",JOY_BUTTON_DPAD_RIGHT:"right",
    JOY_BUTTON_LEFT_SHOULDER:"prev",JOY_BUTTON_RIGHT_SHOULDER:"next"}
const KEYS={KEY_UP:"up",KEY_DOWN:"down",KEY_LEFT:"left",KEY_RIGHT:"right",
    KEY_PAGEUP:"prev",KEY_PAGEDOWN:"next",KEY_BRACKETLEFT:"station-",KEY_BRACKETRIGHT:"station+"}
const BOUNCE:=.080
const MIRROR:=.180
var held:={}
var last:=""
var sources:={}
var age:=0.
var repeating:=""
var owner:=Vector2i.ZERO
var delay:=0.

func reset() -> void:
    held.clear()
    sources.clear()
    last=""
    repeating=""

func advance(dt:float) -> void:
    age+=dt

func repeat_step(dt:float) -> String:
    if repeating=="":return ""
    delay-=dt
    if delay>0.:return ""
    delay=.115
    return repeating

func filter(event:InputEvent,context:String,slider:bool) -> bool:
    var source:Vector2i
    var action:String
    if event is InputEventJoypadButton:
        action=PAD.get(event.button_index,"")
        source=Vector2i(event.device,event.button_index)
    elif event is InputEventKey:
        action=KEYS.get(event.keycode,"")
        if event.keycode==KEY_TAB and context=="panel":
            action="prev" if event.shift_pressed else "next"
        source=Vector2i(-1,event.keycode)
    else:return false
    if not event.pressed:
        held.erase(source)
        if owner==source:repeating=""
        return false
    if action=="":return false
    if event is InputEventKey and event.echo:return true
    # Do not consume keyboard shortcuts that have no equivalent on this screen.
    if event is InputEventKey and event.keycode in [KEY_PAGEUP,KEY_PAGEDOWN] and context not in ["page","reader"]:return false
    if context=="":
        if event is InputEventKey and action in ["left","right","up","down"]:return false
        if action in ["left","right"]:action="station-" if action=="left" else "station+"
    elif context=="page":
        if action in ["left","right"]:action="prev" if action=="left" else "next"
        if action in ["up","down"]:action="station+" if action=="up" else "station-"
    var intent:=context+"/"+action
    if held.has(source):return true
    var already_held:=held.values().has(intent)
    held[source]=intent
    if already_held or (last==intent and (age<BOUNCE or (age<MIRROR and not sources.has(source)))):
        sources[source]=true
        return true
    sources.clear()
    sources[source]=true
    last=intent
    age=0.
    repeating=""
    if context=="panel" and (action in ["up","down"] or (slider and action in ["left","right"])):
        repeating=action
        owner=source
        delay=.42
    return false
