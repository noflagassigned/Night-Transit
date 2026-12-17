extends Control
## All interactions have a D-pad path. Shared point/keyboard/pad geometry.
signal command(id:String)
signal play(id:int)
signal adjust(id:String,value:float)
signal cycle(id:String,direction:int)

const Audio=preload("res://sound.gd")
const Route=preload("res://world/line.gd")
const PRINTS={"pages":preload("res://media/pages.png"),"ticket":preload("res://media/ticket.png"),"paper":preload("res://media/paper.png"),
    "guide":preload("res://media/guide.png"),"card":preload("res://media/card.png")}
const AMBER=Color("daa566")
const SOFT=Color("93aaa8")
const IVORY=Color("e1d3bb")
const EDGE=Color("51483d")
const TABS=["Seat","Room","Radio","Picture","OLED","Rest"]
const MENUS=[
    ["lounge","stand","bed","seat","lamp","level","curtain","draw","rain","route","weather"],
    ["ceiling","door","bedside","tea","wipe","blanket","time","print","read","books"],
    ["radio","band","track","star","favorites","playlist","shuffle","music","rails","rain_sound","cabin"],
    ["quality","limit","tone","brightness","ui","speed","deadzone","hints","stats","full","test_run","benchmark"],
    ["tone","shadows","warm","reflect","mist","dial","spill","brightness","ui","grain","calibrate"],
    ["timer","sleep","sound_off","home","controls","recline","quit"]]
const LOUNGE_ROWS=[
    ["seat","lounge","reading","cafe","aisle","library","lamp","level","rain","route","weather"],
    ["ceiling","library","tea","wipe","time","print","read","books"]]
const LABELS={
    "books":"Books","lounge":"Observation lounge","reading":"Reading booth","cafe":"Café table",
    "aisle":"Walk the aisle","library":"Music library",
    "stand":"Stand up","seat":"Window seat","bed":"Lie down","home":"Start position",
    "door":"Slide door","ceiling":"Ceiling light","bedside":"Bedside radio",
    "tea":"Pour tea","wipe":"Wipe glass","blanket":"Raise blanket","time":"Set clock",
    "playlist":"Playlist","shuffle":"Shuffle","stats":"Performance",
    "shadows":"Shadow detail","reflect":"Reflections","warm":"Warmth","mist":"Condensation",
    "grain":"Fine film grain","dial":"Radio dial","calibrate":"Black level check",
    "lamp":"Reading lamp","level":"Lamp strength","curtain":"Curtains","draw":"Draw curtains",
    "weather":"Weather","rain":"Rainfall","route":"Scenery","recline":"Recline","centre":"Centre view",
    "print":"On the table","read":"Read","radio":"Receiver","band":"Station","track":"Music library",
    "star":"Favourite","favorites":"Play a favourite","music":"Music","rails":"Wheels",
    "rain_sound":"Rain sound","cabin":"Carriage & passing","sound_off":"Mute all",
    "quality":"Graphics","limit":"Frame limit","tone":"Night grade","brightness":"Brightness",
    "ui":"Menu brightness","spill":"Passing lights","speed":"Look speed","deadzone":"Stick dead zone",
    "hints":"Show hints","test_run":"Test route","benchmark":"Benchmark","full":"Full screen","timer":"Sleep timer","sleep":"Sleep with black screen",
    "controls":"Controls","quit":"Leave train"}
const CHOICES={
    "test_run":["5.1 reference","Crossing","5.1 • Uncapped","Crossing • Uncapped","After the Rain","Rain • Uncapped","Rain • 30 min"],
    "quality":["Battery","Balanced","Quality","Desktop","Ultra","Midnight Ultra"],
    "limit":["30 fps","40 fps","45 fps","60 fps","System"],
    "tone":["OLED night","Extra dim","Standard","Blackroom","Midnight Cinema"],
    "timer":["No timer","15 min","30 min","45 min","60 min","90 min"],
    "weather":preload("res://world/weather.gd").NAMES,
    "route":["Journey"]+Route.REGIONS,
    "home":["Window seat","Bed","Panorama","Reading booth","Café table"],
    "playlist":["Station","Overnight","Late Set","Moonlight","Still Lit","Crossing","Living Window"],
    "print":["Ticket","Newspaper","Timetable","Postcard","Printed spread"]}
const STEPS={"shadows":.05,"warm":.05,"reflect":.05,"mist":.05,"dial":.05,"level":.05,"draw":.05,"rain":.05,"music":.05,"rails":.05,"rain_sound":.05,
    "cabin":.05,"brightness":.05,"ui":.05,"speed":.05,"deadzone":.02,"spill":.05}
const LOW={"brightness":.15,"ui":.5,"level":.10,"deadzone":.06}
const HIGH={"deadzone":.46}
const HELP=[
    ["Stand / sit • move","E  •  WASD","L3  •  Left stick"],
    ["Look • zoom","Drag • wheel","Right stick • LT / RT"],
    ["Lounge • return to seat","J  /  Space","Seat page / B"],
    ["Use object","Click or Enter","A at centre"],
    ["Light • curtains • rain","L / C / G","Y / LB / RB"],
    ["Radio • library","R / M","X / Radio page"],
    ["Lamp strength","− / +","D-pad ↑ ↓"],
    ["Ticket • hide hints","T / H","View / R3"],
    ["Reading shelf","B","Room / Books"],

    ["Menu • tabs","Esc / Tab","Menu / LB  RB"],
    ["Adjust • select","Arrows / Enter","D-pad / A"]]
const TOP=133.
const ROW_HEIGHT=45.
const WIDTH=490.
const HEIGHT=669.
var options:Dictionary
var standing:=false
var lounge:=false
var cursor:=Vector2i.ZERO
const LIST=Vector2(1228.,664.)
const CELL=Vector2(236.,27.5)

func rows() -> Array:
    return LOUNGE_ROWS[tab] if lounge and tab<2 else MENUS[tab]

func cursor_track() -> int:
    return Audio.CATALOG[cursor.x][cursor.y]

func library_hit(pos:Vector2) -> bool:
    var cell:=(pos-(size-LIST)*.5-Vector2(24.,146.))/CELL
    if cell.x<0. or cell.y<0. or cell.x>=Audio.CATALOG.size() or cell.y>=Audio.CATALOG[int(cell.x)].size():return false
    cursor=Vector2i(cell)
    return true

var brightness:=1.
var time_text:="02:37"
var perf:=""
var timer:=0.
var move_anchor:=Vector2.ZERO
var touch_axis:=Vector2.ZERO
var from_book:=false
var page:=""
var tab:=0
var selected:=0
var pad:=false
var touch:=false
var moving:=-1
var hints:=0.
var idle_label:=""
var help_alpha:=0.
var hovered:=false
var keyboard_help:=true
var last_page:=""
var program:=0
var sleeping:=false
var transition:=0.
var notice:=""
var notice_time:=0.

func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter=Control.MOUSE_FILTER_IGNORE

func open(p:String) -> void:
    if page=="panel" and p not in ["panel",""]: last_page="panel"
    if p=="": last_page=""
    page=p
    hints=0.
    moving=-1
    if p=="panel": selected=0
    if p=="library":
        cursor.x=Audio.band_of(program)
        cursor.y=Audio.CATALOG[cursor.x].find(program)
    hovered=false
    queue_redraw()

func back() -> void:
    if page not in ["panel",""] and last_page=="panel":
        page="panel"
        last_page=""
        queue_redraw()
    else: open("")

func notify(text:String) -> void:
    notice=text
    notice_time=2.6
    queue_redraw()

func animate(dt:float,hold:bool) -> void:
    timer+=dt
    if options.stats and timer>=.5:
        var fps:=Engine.get_frames_per_second()
        var calls:=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
        var tris:=Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
        perf="%d fps   ·   %.1f ms avg   ·   %d draws   ·   %dk prim.   ·   %s  %s"%[fps,1000./maxi(fps,1),int(calls),int(tris/1000),CHOICES.quality[options.quality],CHOICES.limit[options.limit]]
        timer=0.
        queue_redraw()
    hints=maxf(0.,hints-dt)
    var prior_notice:=notice_time
    notice_time=maxf(0.,notice_time-dt)
    var to:=1.0 if (hints>0. or idle_label!="" or notice_time>0.) and keyboard_help and not hold else 0.
    var prior:=help_alpha
    help_alpha=move_toward(help_alpha,to,dt*3.)
    if prior!=help_alpha or (prior_notice>0. and notice_time<=0.): queue_redraw()

func origin() -> Vector2:
    return Vector2(round(size.x-WIDTH-24),round((size.y-HEIGHT)*.5))

func current() -> String:
    return rows()[selected]

func row_height() -> float:
    # Fit the longer Radio page above the common footer on a 720p canvas.
    return minf(ROW_HEIGHT,floor(450./rows().size()))

func get_row(pos:Vector2) -> int:
    var p:=pos-origin()
    if p.x<12 or p.x>WIDTH-12: return -1
    var index:=floori((p.y-TOP)/row_height())
    return index if index>=0 and index<rows().size() else -1

func motion(pos:Vector2) -> void:
    if page=="library":
        if library_hit(pos):queue_redraw()
        return
    if page!="panel": return
    if moving>=0:
        slide(pos)
        return
    var hit:=get_row(pos)
    hovered=hit>=0
    if hovered: selected=hit
    queue_redraw()

func switch_tab(delta:int) -> void:
    tab=posmod(tab+delta,TABS.size())
    moving=-1
    selected=0
    hovered=false
    queue_redraw()

func press(pos:Vector2) -> void:
    if page=="library":
        if library_hit(pos):
            var rel:=pos-(size-LIST)*.5-Vector2(24.,146.)
            if fmod(rel.x,CELL.x)>CELL.x-51.:command.emit("star")
            else:play.emit(cursor_track())
        else:back()
        queue_redraw()
        return
    var diff:=pos-origin()
    if page!="panel" or not Rect2(0,0,WIDTH,HEIGHT).has_point(diff) or (diff.y<70 and diff.x>420):
        back()
        return
    if diff.y>=78. and diff.y<128.:
        switch_tab(clampi(int((diff.x-16.)/76.),0,5)-tab)
        return
    var i:=get_row(pos)
    if i<0:return
    selected=i
    if STEPS.has(current()) and diff.x>=217.:
        moving=i
        slide(pos)
    elif current()=="track" and (diff.x<215. or (diff.x>264. and diff.x<430.)):open("library")
    elif CHOICES.has(current()) or current() in ["band","track","favorites","time"]:
        cycle.emit(current(),-1 if diff.x>=215. and diff.x<292. else 1)
    else: navigate("accept")
    queue_redraw()

func slide(pos:Vector2) -> void:
    var key:String=rows()[moving]
    adjust.emit(key,snappedf(lerpf(LOW.get(key,0.),HIGH.get(key,1.),
        clampf((pos.x-origin().x-234.)/156.,0.,1.)),.01))
    queue_redraw()

func navigate(which:String) -> void:
    if page=="library":
        match which:
            "left","right":
                cursor.x=posmod(cursor.x+(-1 if which=="left" else 1),Audio.CATALOG.size())
                cursor.y=mini(cursor.y,Audio.CATALOG[cursor.x].size()-1)
            "up":cursor.y=posmod(cursor.y-1,Audio.CATALOG[cursor.x].size())
            "down":cursor.y=posmod(cursor.y+1,Audio.CATALOG[cursor.x].size())
            "accept":play.emit(cursor_track())
        queue_redraw()
        return
    if page!="panel":
        # A mapped arrow or a held D-pad direction must not turn a page into Back.
        if which=="accept":back()
        return
    var id:=current()
    var count:int=rows().size()
    match which:
        "up": selected=posmod(selected-1,count)
        "down": selected=posmod(selected+1,count)
        "left","right","accept":
            var way:=-1 if which=="left" else 1
            if STEPS.has(id):
                if which!="accept": adjust.emit(id,float(options[id])+way*STEPS[id])
            elif id=="track" and which=="accept":open("library")
            elif CHOICES.has(id) or id in ["band","track","favorites","time"]:
                cycle.emit(id,way)
            elif which=="accept": command.emit(id)
            elif options.has(id) and options[id] is bool and options[id]!=(way>0):
                command.emit(id)
    queue_redraw()

func label(pos:Vector2,s:String,pt:int,c:Color,alignment:=HORIZONTAL_ALIGNMENT_LEFT,width:float=-1) -> void:
    draw_string(ThemeDB.fallback_font,pos,s,alignment,width,pt,c)

func stripe(x:float,y:float,w:float,col:Color) -> void:
    draw_rect(Rect2(x,y,w,1),col)

func value(id:String) -> String:
    if id=="time":return time_text
    if CHOICES.has(id): return CHOICES[id][options[id]]
    match id:
        "band": return Audio.FM[Audio.band_of(program)]+" FM"
        "track": return Audio.TITLES[program]
        "star":return "Saved" if Audio.saved(options,program) else "Off"
        "favorites":return "Browse" if options.stars or not options.get("saved_tracks",[]).is_empty() else "None yet"
        "full":return "Off" if DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_WINDOWED else "On"
        "curtain":return "Open" if options.draw<=0. else ("Closed" if options.draw>=1. else "Partly drawn")
    if options.has(id) and options[id] is bool: return "On" if options[id] else "Off"
    return "›"

func draw_tip() -> void:
    if help_alpha<=0:return
    var tip:="Drag  Look    ·    E  Stand    ·    J  Lounge    ·    M  Music    ·    Esc  Controls"
    if pad: tip="L3  Stand    ·    A  Interact    ·    Menu  Lounge & music"
    elif touch: tip="Swipe to look    ·    Tap an object    ·    Tap the table for controls"
    if lounge:
        tip="E  Walk    ·    M  Music library    ·    Space  Sleeper"
        if pad:tip="L3  Walk    ·    A  Use    ·    B  Sleeper"
        elif touch:tip="Tap the record sleeve for music or the door for the sleeper"
    if standing:
        tip="WASD  Walk    ·    Drag  Look    ·    Space  Window seat"
        if pad:tip="Left  Walk    ·    Right  Look    ·    A  Use    ·    B  Seat"
        elif touch:tip="Drag left side to walk    ·    Swipe right side to look"
    if lounge and standing and not touch:
        tip="L3  Sit nearby    ·    A  Use    ·    B  Sleeper" if pad else "WASD  Walk    ·    E  Sit nearby    ·    Space  Sleeper"
    if idle_label!="":tip=idle_label
    if notice_time>0.:tip=notice
    var w:=ceilf(ThemeDB.fallback_font.get_string_size(tip,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x)+38.
    var alpha:=help_alpha
    draw_rect(Rect2((size.x-w)*.5,size.y-60,w,38),Color(.009,.018,.022,.92*help_alpha))
    label(Vector2(0,size.y-35),tip,17,Color(IVORY,alpha),HORIZONTAL_ALIGNMENT_CENTER,size.x)
    if pad and idle_label!="" and notice_time<=0.:
        draw_arc(size*.5,4.,0.,TAU,18,Color(AMBER,alpha),1.6,true)

func draw_reading() -> void:
    var texture:Texture2D=PRINTS[page]
    var ext:=texture.get_size()
    ext*=minf(size.x*.78/ext.x,size.y*.85/ext.y)
    draw_texture_rect(texture,Rect2((size-ext)*.5,ext),false,Color("d4b994"))

func draw_help() -> void:
    draw_set_transform((size-Vector2(772,598))*.5)
    draw_rect(Rect2(0,0,772,598),Color("070f12"))
    label(Vector2(30,49),"From your seat",26,IVORY)
    label(Vector2(343,47),"Keyboard",17,AMBER)
    label(Vector2(554,47),"Controller",17,AMBER)
    for i in HELP.size():
        var y:=94.+41*i
        stripe(30,y-29,712,EDGE)
        for j in 3: label(Vector2([30,343,554][j],y),HELP[i][j],18,IVORY if j>0 else SOFT)
    label(Vector2(30,564),"Esc   /   B    Return",17,AMBER)

func draw_star(at:Vector2,saved:bool) -> void:
    # Some export fonts omit both Unicode stars. Use the same vector on all devices.
    var points:=PackedVector2Array()
    for i in 10:
        var direction:=Vector2.UP.rotated(i*TAU/10.)
        points.append(at+direction*(10.5 if i%2==0 else 5.))
    if saved:draw_colored_polygon(points,AMBER)
    points.append(points[0])
    draw_polyline(points,AMBER if saved else SOFT,1.5,true)

func draw_library() -> void:
    draw_set_transform(((size-LIST)*.5).round())
    draw_rect(Rect2(Vector2.ZERO,LIST),Color("091413"))
    draw_rect(Rect2(Vector2.ZERO,LIST),EDGE,false)
    stripe(0,0,LIST.x,AMBER)
    label(Vector2(36,52),"Music library",30,IVORY)
    label(Vector2(36,81),"02:37     /     %d  RECORDINGS"%Audio.FILES.size(),14,SOFT)
    label(Vector2(336,55),"Playing    ·    "+Audio.TITLES[program] if options.radio else "Receiver off",18,AMBER)
    label(Vector2(886,55),CHOICES.playlist[options.playlist],16,SOFT)
    if options.shuffle:label(Vector2(886,80),"Shuffle on",15,AMBER)
    label(Vector2(1175,55),"×",26,IVORY)
    for column in Audio.CATALOG.size():
        var x:=24.+column*CELL.x
        label(Vector2(x+13.,122.),Audio.FM[column]+"   /   "+Audio.BANDS[column],17,AMBER)
        stripe(x+12.,136.,CELL.x-24.,EDGE)
        for row in Audio.CATALOG[column].size():
            var id:int=Audio.CATALOG[column][row]
            var y:float=146.+row*CELL.y
            var focus:=cursor==Vector2i(column,row)
            if focus:draw_rect(Rect2(x,y,CELL.x-5.,CELL.y-2),Color("203630"))
            if program==id and options.radio:draw_circle(Vector2(x+13,y+14),4.,AMBER)
            label(Vector2(x+24,y+19),Audio.TITLES[id],13 if Audio.TITLES[id].length()>20 else (15 if Audio.TITLES[id].length()>17 else 16),IVORY if focus or program==id else SOFT)
            if id in Audio.CATALOG[4]:draw_rect(Rect2(x+3.,y+5.,2.,16.),AMBER)
            var saved:=Audio.saved(options,id)
            draw_star(Vector2(x+CELL.x-26.,y+14.),saved)
    stripe(36,591.,LIST.x-72.,EDGE)
    var hint:="Arrows  Browse    ·    Enter  Play    ·    F  Favourite    ·    Esc  Back"
    if pad:hint="D-pad  Browse    ·    A  Play    ·    X  Favourite    ·    B  Back"
    elif touch:hint="Tap a title to play or its star to save"
    label(Vector2(36,630),hint,17,IVORY)
    label(Vector2(842,630),"89.2 FM    /    12 new recordings",15,AMBER)

func _draw() -> void:
    # Display the numbered calibration patches without game or menu dimming.
    var scale_ui:=1. if page=="calibrate" else brightness
    self_modulate=Color(scale_ui,scale_ui,scale_ui,1.)
    if transition>0.:
        draw_rect(Rect2(Vector2.ZERO,size),Color(0,0,0,transition))
    if sleeping or page=="books":return
    if page=="calibrate":
        draw_rect(Rect2(Vector2.ZERO,size),Color.BLACK)
        label(Vector2(0,size.y*.29),"Black level",26,IVORY,HORIZONTAL_ALIGNMENT_CENTER,size.x)
        for i in 8:
            var code:int=[0,2,4,6,8,12,16,24][i]
            var v:=float(code)/255.
            var start:=Vector2(size.x*.5-388.+i*98,size.y*.41)
            draw_rect(Rect2(start,Vector2(88,89)),Color(v,v,v))
            label(start+Vector2(0,124),str(code),18,SOFT,HORIZONTAL_ALIGNMENT_CENTER,88.)
        label(Vector2(0,size.y*.74),"Display test   ·   Levels 8 to 24 should be distinct.   ·   B / Esc to return",18,SOFT,HORIZONTAL_ALIGNMENT_CENTER,size.x)
        return
    if page=="":
        if options.stats and perf!="":
            draw_rect(Rect2(14,14,704,37),Color(.012,.021,.03,.82))
            label(Vector2(28,39),perf,17,SOFT)
        if move_anchor!=Vector2.ZERO:
            draw_circle(move_anchor,63,Color(.27,.36,.4,.28))
            draw_circle(move_anchor+touch_axis*55.,21,Color(.69,.6,.45,.44))
        draw_tip()
        if touch and transition==0. and options.hints and help_alpha>.01:
            draw_circle(Vector2(size.x-51.,size.y-49.),27,Color(.016,.024,.024,.59))
            label(Vector2(size.x-78.,size.y-45.),"•••",17,SOFT,HORIZONTAL_ALIGNMENT_CENTER,54)
        return
    draw_rect(Rect2(Vector2.ZERO,size),Color(0,0,0,.20 if page=="panel" else .72))
    if page=="library":
        draw_library()
        return
    if page=="controls":
        draw_help()
        return
    if PRINTS.has(page):
        draw_reading()
        return
    draw_set_transform(origin())
    draw_rect(Rect2(0,0,WIDTH,HEIGHT),Color("070f12"))
    draw_rect(Rect2(0,0,WIDTH,HEIGHT),EDGE,false,1.)
    stripe(0,0,WIDTH,AMBER)
    for i in 3:
        var y:=25.+6.*i
        draw_polyline(PackedVector2Array([Vector2(26,y+5),Vector2(40,y),Vector2(54,y+5)]),AMBER,2.5,true)
    label(Vector2(70,45),"Night Transit",27,IVORY)
    label(Vector2(26,70),("O B S E R V A T I O N     /     " if lounge else "S L E E P E R    0 7     /     ")+time_text,14,AMBER)
    for i in [-1,1]:draw_line(Vector2(441,40-i*7),Vector2(455,40+i*7),SOFT,1.6,true)
    stripe(17,123,456,EDGE)
    for i in TABS.size():
        label(Vector2(17+76*i,109),TABS[i],17,AMBER if tab==i else SOFT,HORIZONTAL_ALIGNMENT_CENTER,76.)
        if tab==i:stripe(17+76*i,123,76,AMBER)
    var pitch:=row_height()
    for i in rows().size():
        var id:String=rows()[i]
        var y:float=TOP+(i+.5)*pitch
        if i==selected and (hovered or not touch):
            draw_rect(Rect2(13,y-(pitch-3.)*.5,WIDTH-26,pitch-3.),Color("192929"))
            draw_rect(Rect2(13,y-(pitch-3.)*.5,2,pitch-3.),AMBER)
        label(Vector2(26,y+6),("Sleeper 07" if lounge and id=="seat" else ("Panorama" if lounge and id=="lounge" else ("Sip tea" if lounge and id=="tea" else LABELS[id]))),18,IVORY if id!="quit" else SOFT)
        if STEPS.has(id):
            var v:=float(options[id])
            var length:=156.*inverse_lerp(LOW.get(id,0.),HIGH.get(id,1.),v)
            draw_rect(Rect2(234,y-2,156,4),Color("324241"))
            draw_rect(Rect2(234,y-2,length,4),AMBER)
            draw_circle(Vector2(234+length,y),6.,IVORY,true,-1.,true)
            label(Vector2(398,y+6),"%d%%"%roundi(v*100.),17,IVORY,HORIZONTAL_ALIGNMENT_RIGHT,65)
        elif CHOICES.has(id) or id in ["band","track","favorites","time"]:
            label(Vector2(233,y+6),"‹",22,AMBER)
            label(Vector2(448,y+6),"›",22,AMBER)
            label(Vector2(244,y+6),value(id),15 if value(id).length()>18 else 17,AMBER,HORIZONTAL_ALIGNMENT_CENTER,199)
        else:
            label(Vector2(242,y+6),value(id),17,AMBER,HORIZONTAL_ALIGNMENT_RIGHT,214)
    if tab==5:
        label(Vector2(26,483),"A black screen stops scene rendering.",17,SOFT)
        label(Vector2(26,512),"The timer fades sound to silence.",17,SOFT)
        label(Vector2(26,541),"Press any button or tap to wake.",17,SOFT)
    stripe(24,594,442,EDGE)
    var note:String=Audio.FM[Audio.band_of(program)]+"    /    "+Audio.BANDS[Audio.band_of(program)]+"    ·    "+Audio.TITLES[program]
    if tab==3: note=["75% scale    /    Light rain shader","90% scale    /    2× MSAA","100% scale    /    2× MSAA    /    Fine rain","100% scale    /    4× MSAA    /    Fine rain","4× MSAA   /   Wet glass, city detail & reflections","4× MSAA   /   Deep blue dusk & wet highlights"][options.quality]
    if tab==4:note="Adjust until folds are visible in the dark curtains."
    if current()=="playlist":note=["Play this station’s recordings.","Play all 66 recordings once before repeating.","Play all nine pieces from the Late Set.","Play the six Moonlight recordings.","Play the six Windows Still Lit recordings.","Play the six Long Crossing recordings.","Play all twelve Living Window recordings."][options.playlist]
    if current()=="weather":note="Hold a climate or let the night change slowly."
    if current()=="rain":note="Adjust to return to manual weather."
    if current()=="shuffle":note="Play each song once in a random order."
    if current()=="track":note="A / Enter opens the library. Arrows change music."
    if current()=="books":note="Your EPUB shelf   ·   Add books or continue reading."
    if current()=="books" and from_book:note="Return to your open book."
    if current()=="lounge":note="Three tables, a walking aisle and a wider view."
    if current()=="time":note="Five minutes per step. The clock runs in real time."
    if current()=="limit" and options.limit==4:note="No in-game cap. Use your system frame limiter."
    if current()=="test_run":note="Compare the same four views across graphics settings."
    if current() in ["test_run","benchmark"]:
        if options.test_run==6:note="30 minutes   ·   Five views   ·   B or Esc to stop"
        elif options.test_run in [2,3,5]:note="Test only   ·   Requests no cap and V-Sync off"
        elif options.test_run==4:note="38 seconds   ·   Five views   ·   B or Esc to stop"
        elif current()=="benchmark":note="30 seconds   ·   Four views   ·   B or Esc to stop"
    if current()=="stats":note="FPS and mean frame interval are refreshed twice a second."
    if current()=="bedside":note="Move the receiver between the table and the bed."
    if notice_time>0.:note=notice
    label(Vector2(26,621),note,15 if note.length()>49 else 16,AMBER)
    var help:="Tab  Pages     ·     Arrows  Adjust     ·     Esc  Back"
    if pad:help="LB  RB   Pages    ·    D-pad   Adjust    ·    B   Back"
    elif touch:help="Tap outside to return to the window"
    if from_book:
        help="LB / RB   Tabs    ·    D-pad   Adjust    ·    B   Resume book" if pad else "Tab   Pages    ·    Arrows   Adjust    ·    Esc   Resume book"
        if touch:help="Tap outside to return to your book"
    label(Vector2(26,649),help,16,SOFT)
