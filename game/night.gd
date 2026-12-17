extends Node3D

const Sleeper=preload("res://world/sleeper.gd")
const Sound=preload("res://sound.gd")
const ControlPanel=preload("res://panel.gd")
const Reader=preload("res://reading/reader.gd")
const Passenger=preload("res://passenger.gd")
var rider:=Passenger.new()
const HOME=Vector2(3.,-8.65)
const FILE="user://seat-04.cfg"
const DEFAULTS={
    "ceiling":false,"door":false,"bedside":false,"blanket":true,"home":0,
    "stats":false,"grain":false,"playlist":0,"shuffle":false,"shadows":.14,"reflect":.83,"warm":.08,
    "mist":.34,"dial":.78,"clock_delta":0,
    "lamp":true,"level":.77,"curtain":false,"draw":0.,"radio":true,
    "rain":.68,"weather":0,"route":0,"recline":false,"print":0,"music":.59,
    "rails":.68,"rain_sound":.68,"cabin":.58,"sound_off":false,
    "band":0,"track":24,"stars":0,"timer":0,
    "brightness":.94,"ui":.87,"speed":.48,"hints":true,
    "quality":1,"limit":2,"test_run":0,"tone":0,"spill":.68,"deadzone":.19}
const KEYS={KEY_B:"books",KEY_J:"journey",KEY_M:"library",KEY_L:"lamp",KEY_C:"curtain",KEY_R:"radio",KEY_G:"rain",KEY_E:"toggle_walk",KEY_Q:"bed",KEY_F3:"stats",KEY_O:"door",KEY_V:"ceiling",KEY_H:"hints",
    KEY_SPACE:"centre",KEY_ESCAPE:"menu",KEY_F11:"full",KEY_T:"ticket",KEY_F:"star"}
const NAV={KEY_UP:"up",KEY_DOWN:"down",KEY_RIGHT:"right",KEY_LEFT:"left",KEY_ENTER:"accept",KEY_SPACE:"accept"}
const PAD_KEYS={JOY_BUTTON_Y:"lamp",JOY_BUTTON_X:"radio",JOY_BUTTON_LEFT_SHOULDER:"curtain",
    JOY_BUTTON_RIGHT_SHOULDER:"rain",JOY_BUTTON_B:"centre",JOY_BUTTON_START:"menu",
    JOY_BUTTON_LEFT_STICK:"toggle_walk",JOY_BUTTON_RIGHT_STICK:"hints",JOY_BUTTON_BACK:"ticket"}
const PAD_NAV={JOY_BUTTON_DPAD_UP:"up",JOY_BUTTON_DPAD_DOWN:"down",JOY_BUTTON_DPAD_LEFT:"left",
    JOY_BUTTON_DPAD_RIGHT:"right",JOY_BUTTON_A:"accept"}
const DESCS={"lounge":"Observation lounge","cafe":"Café table","reading":"Reading booth","library":"Music library","bed":"Lie down","door":"Slide door","seat":"Window seat","tea":"Pour tea",
    "blanket":"Adjust blanket","clock":"Advance five minutes","ceiling":"Ceiling light",
    "wipe":"Wipe glass","pages":"Reading shelf","card":"Read postcard","lamp":"Reading lamp","radio":"Receiver","curtain":"Curtains","ticket":"Your ticket",
    "rain":"Rainfall","menu":"Controls","tune":"Next station","volume":"Music level","guide":"Timetable"}

var cabin:=Sleeper.new()
var sound:=Sound.new()
var panel:=ControlPanel.new()
var reader:=Reader.new()
var benchmark:=preload("res://benchmark.gd").new()
var camera:=Camera3D.new()
# Both cameras share one viewport. Only the current one renders.
var glass_camera:=Camera3D.new()
var glass_pan:=Vector2.ZERO
var glass_zoom:=0.
var grade:=ShaderMaterial.new()
var world:=SubViewport.new()
var screen:=TextureRect.new()
var settings:Dictionary=DEFAULTS.duplicate()
# The legacy integer mirrors only the first 54 recordings. New entries use
# stable, human-readable stems so track 64 cannot alias track 0 on disk.
func fresh_radio() -> void:
    settings.playlist=Sound.ALL
    settings.shuffle=true
    sound.playlist=Sound.ALL
    sound.set_shuffle(true,settings.track)
var view:=HOME
var aim:=HOME
var zoom:=0.
var lamp:=1.
var curtain:=0.
var radio:=1.
var rain:=.68
var entrance:=0.
var leaving:=false
var stopped:=false
var dirty:=-1.
var pointer:=-1
var origin:=Vector2.ZERO
var turning:=false
var scene_press:=false
var pressed_id:=""
var idle:=0.
var selected:=""
var selected_age:=0.
var pad_id:=-1
var test_mode:=false
var sleep_clock:=-1.
var asleep:=false
var sleep_gain:=1.
var chair:=0.
var navigation:=preload("res://navigation.gd").new()
var controller_look:=Vector2.ZERO
var phone_pair:Node

# A physical Deck button can arrive via both a gamepad and a desktop mapping.
# This guard is for menu transitions. Directional input uses navigation.gd.
const MENU_ECHO_SECONDS:=.18
var held_buttons:={}
var menu_echo_left:=0.
var menu_trigger:=""
var menu_device:=-1
var menu_point:=Vector2.ZERO

func _ready() -> void:
    test_mode=test_mode or OS.get_cmdline_user_args().has("--check")
    # Fill the native 16:10 display in handheld mode. Leave docked monitors alone.
    if (OS.has_feature("linux") or OS.has_feature("windows")) and DisplayServer.get_name()!="headless" and not OS.has_feature("movie"):
        if DisplayServer.screen_get_size()==Vector2i(1280,800) and not OS.get_cmdline_args().has("--windowed"):
            # Some compositors keep the original 720p surface when scaling to
            # fullscreen. Request all 800 lines before handing it to them.
            get_window().size=Vector2i(1280,800)
            DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
    if not test_mode and not OS.has_feature("movie"):
        if FileAccess.file_exists(FILE): read_settings(FILE)
        elif FileAccess.file_exists("user://seat-03.cfg"):read_settings("user://seat-03.cfg")
        elif FileAccess.file_exists("user://seat-02.cfg"):read_settings("user://seat-02.cfg")
        elif FileAccess.file_exists("user://seat-01.cfg"):read_settings("user://seat-01.cfg")
        else:
            fresh_radio()
            settings.weather=1
    if not settings.has("saved_tracks"):settings.saved_tracks=[]
    if settings.home!=0:
        rider.next=[Passenger.SEAT,Passenger.BED,Passenger.PANORAMA,Passenger.LIBRARY,Passenger.CAFE][settings.home]
        rider.place=rider.next
        aim=Passenger.DEFAULT_VIEW[rider.place]
        view=aim
    # Render only 3D at the selected tier. The panel retains native pixel density.
    world.own_world_3d=true
    world.render_target_update_mode=SubViewport.UPDATE_ALWAYS
    add_child(world)
    world.add_child(cabin)
    world.add_child(camera)
    glass_camera.near=.02
    world.add_child(glass_camera)
    cabin.change_room(rider.place>=Passenger.PANORAMA)
    panel.lounge=cabin.in_lounge
    camera.position=rider.eye(0.)
    cabin.minutes=fposmod(157.+settings.clock_delta,1440.)
    cabin.furnishings(.016,settings,rider.place==Passenger.BED and settings.blanket,true)
    camera.fov=54.
    camera.rotation_degrees=Vector3(view.y,view.x,0)
    camera.current=true
    grade.shader=preload("res://world/grade.gdshader")
    screen.texture=world.get_texture()
    screen.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
    screen.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
    screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    screen.material=grade
    screen.mouse_filter=Control.MOUSE_FILTER_IGNORE
    add_child(screen)
    panel.options=settings
    add_child(panel)
    add_child(reader)
    add_child(benchmark)
    reader.closed.connect(func():panel.open("");idle=4.;pointer=-1;turning=false)
    reader.presentation_changed.connect(reading_view)
    reader.backdrop_changed.connect(update_reading_blur)
    reader.controls_requested.connect(book_controls)
    reader.bedtime.connect(func():
        book_controls(false)
        rest(true))
    reader.station_requested.connect(book_station)
    reader.center_requested.connect(center_book_view)
    reader.share_requested.connect(toggle_phone_sharing)
    reader.manual_translation_started.connect(pause_phone_prefetch)
    add_child(sound)
    sound.programme_changed.connect(on_track)
    sound.playlist=settings.playlist
    sound.request(settings.track)
    if not test_mode and not OS.has_feature("web") and OS.get_environment("NIGHT_PHONE_TOKEN")!="":
        phone_pair=preload("res://phone_pair.gd").new()
        add_child(phone_pair)
        phone_pair.start(self)
    lamp=float(settings.lamp)*settings.level
    radio=float(settings.radio)
    curtain=settings.draw
    cabin.route.weather.start(settings.weather,settings.rain)
    rain=cabin.route.weather.state.x
    chair=float(settings.recline)
    panel.hints=0. if OS.has_feature("movie") else 5.5
    panel.keyboard_help=settings.hints
    panel.command.connect(command)
    panel.adjust.connect(adjust)
    panel.cycle.connect(cycle)
    panel.play.connect(select_track)
    panel.touch=DisplayServer.is_touchscreen_available()
    Input.joy_connection_changed.connect(joy_connection)
    var ids:=Input.get_connected_joypads()
    if not ids.is_empty():joy_connection(ids[0],true)
    get_tree().auto_accept_quit=false
    get_viewport().size_changed.connect(rescale)
    cabin.route.set_region(settings.route)
    apply_picture()
    if OS.get_cmdline_user_args().has("--check"):
        var checks=load("res://check.gd").new()
        add_child(checks)
        checks.call_deferred("run",self)

func book_controls(radio_page:bool) -> void:
    # Keep the same book, section, bookmark list and reader subpage alive.
    reader.drag_id=-1
    reader.parallel.cancel_drag()
    reader.hide()
    pointer=-1
    turning=false
    panel.from_book=true
    panel.open("panel")
    panel.tab=2 if radio_page else 3
    panel.selected=1 if radio_page else 0
    reading_view()

func resume_book() -> void:
    panel.from_book=false
    panel.open("books")
    pointer=-1
    turning=false
    reader.echo_left=0.
    reader.show()
    reader.art.queue_redraw()
    reading_view()

func book_station(direction:int) -> void:
    cycle("band",direction)
    var band:=Sound.band_of(sound.wanted)
    reader.message(Sound.FM[band]+" FM    ·    "+Sound.BANDS[band]+"    /    "+Sound.TITLES[sound.wanted])
    reader.note_time=2.4

func pan_view(degrees:Vector2) -> void:
    if glass_camera.current:
        var limit:=Vector2(.12,.05)
        glass_pan=(glass_pan+Vector2(-degrees.x,degrees.y)*.004).clamp(-limit,limit)
    else:aim+=degrees

func zoom_view(amount:float) -> void:
    if glass_camera.current:glass_zoom=clampf(glass_zoom+amount,0.,16.)
    else:zoom=clampf(zoom+amount,0.,18.)

func frame_glass() -> void:
    # Keep the full frustum inside the glass, even on a wide display.
    var bay:=roundf(camera.position.x/Sleeper.Lounge.BAY)*Sleeper.Lounge.BAY if cabin.in_lounge else 0.
    var height:=1.342 if cabin.in_lounge else 1.306
    glass_camera.position=Vector3(bay+glass_pan.x,height+glass_pan.y,.43)
    var fit:=rad_to_deg(2.*atan(1.16*world.size.y/world.size.x))
    glass_camera.fov=maxf(12.,minf(67.,fit)-glass_zoom)

func center_book_view() -> void:
    if glass_camera.current:
        glass_pan=Vector2.ZERO
        glass_zoom=0.
        return
    aim=Passenger.DEFAULT_VIEW[rider.place]
    view.x=wrapf(view.x-aim.x,-180.,180.)+aim.x
    zoom=0.

func reading_view() -> void:
    pointer=-1
    turning=false
    var through:=reader.window_only()
    var changed:=glass_camera.current!=through
    if changed:
        if through:
            frame_glass()
            glass_camera.make_current()
        else:camera.make_current()
    var still:bool=reader.visible and reader.mode not in ["shelf","glance"] and (reader.full_black() or reader.prefs.still)
    world.render_target_update_mode=SubViewport.UPDATE_ALWAYS
    if still:
        # A different camera needs one new frame even in a frozen view.
        world.render_target_update_mode=SubViewport.UPDATE_ONCE if changed and not reader.full_black() else SubViewport.UPDATE_DISABLED
    apply_picture()
    if still:Engine.max_fps=30
    update_reading_blur()

func update_reading_blur(active_reader:Reader=reader) -> void:
    var amount:=0.
    if not active_reader.parallel.active and active_reader.text_only() and active_reader.prefs.blur>0 and active_reader.size.x>0. and active_reader.size.y>0.:
        var rect:=active_reader.page_rect()
        var a:=rect.position/active_reader.size
        var b:=rect.end/active_reader.size
        grade.set_shader_parameter("page_rect",Vector4(a.x,a.y,b.x,b.y))
        amount=[0.,3.5,7.][active_reader.prefs.blur]
    grade.set_shader_parameter("reading_blur",amount)

func show_books() -> void:
    if panel.from_book:
        resume_book()
        return
    panel.open("books")
    pointer=-1
    turning=false
    navigation.repeating=""
    rider.reset_touch()
    panel.move_anchor=Vector2.ZERO
    if test_mode:
        var test_folder:=OS.get_environment("NIGHT_TEST_BOOKS")
        if test_folder=="":test_folder="user://reading-check-"+str(OS.get_process_id())
        reader.begin(test_folder,test_folder.path_join("test-state-%d.json"%OS.get_process_id()))
    else:reader.begin()

func rescale() -> void:
    var extent:Vector2=Vector2(get_window().size)*[.75,.90,1.,1.,1.,1.][settings.quality]
    if extent.x>0 and extent.y>0: world.size=Vector2i(extent.round())

func apply_picture() -> void:
    rescale()
    world.msaa_3d=Viewport.MSAA_2X if settings.quality>=1 else Viewport.MSAA_DISABLED
    if settings.quality>=3:world.msaa_3d=Viewport.MSAA_4X
    cabin.quality(settings.quality)
    var oled:bool=settings.tone!=2
    grade.set_shader_parameter("blacks",1. if oled else 0.)
    grade.set_shader_parameter("rolloff",1. if oled else .25)
    grade.set_shader_parameter("vignette",1. if oled else .61)
    grade.set_shader_parameter("dim",settings.brightness*[1.,.57,1.06,.34,.85][settings.tone])
    grade.set_shader_parameter("midnight",settings.quality==5 and oled)
    grade.set_shader_parameter("cinema",settings.tone==4)
    grade.set_shader_parameter("grain",settings.grain)
    grade.set_shader_parameter("warmth",minf(1.,settings.warm+(.24 if settings.tone==3 else 0.)))
    grade.set_shader_parameter("shadows",settings.shadows-.14)
    var ui:float=settings.ui*[1.,.80,1.,.65,.84][settings.tone]
    panel.brightness=ui
    panel.queue_redraw()
    Engine.max_fps=12 if asleep else [30,40,45,60,0][settings.limit]

func read_settings(path:String) -> void:
    var cfg:=ConfigFile.new()
    if cfg.load(path)!=OK:return
    for k in DEFAULTS:
        var v=cfg.get_value("seat",k,DEFAULTS[k])
        if typeof(v)!=typeof(DEFAULTS[k]): continue
        if v is float:
            if not is_finite(v):continue
            v=clampf(v,ControlPanel.LOW.get(k,0.),ControlPanel.HIGH.get(k,1.))
        if v is int:
            var high:int={"track":Sound.FILES.size()-1,"band":Sound.BANDS.size()-1,"stars":(1<<Sound.EARLIER.size())-1,"clock_delta":1439}.get(k,0)
            if ControlPanel.CHOICES.has(k):high=ControlPanel.CHOICES[k].size()-1
            v=clampi(v,0,high)
        settings[k]=v
    settings.saved_tracks=[]
    var stored=cfg.get_value("radio","favourites_v2",[])
    if stored is Array:
        for stem in stored:
            if stem is String and Sound.FILES.find(stem)>=Sound.EARLIER.size() and stem not in settings.saved_tracks:
                settings.saved_tracks.append(stem)
    if not cfg.has_section_key("seat","playlist"):
        settings.playlist=Sound.ALL if cfg.get_value("seat","overnight",false)==true else Sound.STATION
    if not cfg.has_section_key("seat","draw"): settings.draw=float(settings.curtain)
    settings.curtain=settings.draw>.001
    settings.band=Sound.band_of(settings.track)
    if settings.playlist in Sound.COLLECTIONS and not Sound.COLLECTIONS[settings.playlist].has(settings.track):settings.playlist=Sound.STATION

    sound.playlist=settings.playlist
    sound.set_shuffle(settings.shuffle,settings.track,cfg.get_value("radio","order",[]))

func write_settings(path:String) -> bool:
    var cfg:=ConfigFile.new()
    for k in DEFAULTS:
        cfg.set_value("seat",k,settings[k])
    var stems:Array=[]
    for id in Sound.FILES.size():
        if Sound.saved(settings,id):stems.append(Sound.FILES[id])
    cfg.set_value("radio","favourites_v2",stems)
    if settings.shuffle and sound.shuffle:
        # The decoder may still be fading out the previous song.
        cfg.set_value("seat","track",sound.wanted)
        cfg.set_value("radio","order",sound.shuffle.order)
    if cfg.save(path+".tmp")!=OK:return false
    return DirAccess.rename_absolute(ProjectSettings.globalize_path(path+".tmp"),ProjectSettings.globalize_path(path))==OK

func _notification(what:int) -> void:
    if what==NOTIFICATION_WM_CLOSE_REQUEST:command("quit")
    if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(benchmark) and benchmark.active and not benchmark.done:
        benchmark.close()
    if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
        held_buttons.clear()
        navigation.reset()
        if is_instance_valid(reader):reader.drag_id=-1
        menu_echo_left=0.
        pointer=-1
        navigation.repeating=""
        turning=false
        rider.reset_touch()
        panel.move_anchor=Vector2.ZERO
        if is_instance_valid(panel):panel.moving=-1

func joy_connection(id:int,connected:bool) -> void:
    if not connected:
        navigation.reset()
        for button in held_buttons.keys():
            if button.x==id:held_buttons.erase(button)
        if menu_device==id:menu_echo_left=0.
    if connected:
        pad_id=id
        panel.pad=true
        panel.touch=false
    elif id==pad_id:
        pad_id=-1
        for other in Input.get_connected_joypads():
            if other!=id:pad_id=other
        panel.pad=pad_id>=0
        navigation.repeating=""
        controller_look=Vector2.ZERO
        idle=0.
    panel.queue_redraw()

func on_track(id:int) -> void:
    panel.program=id
    settings.band=Sound.band_of(id)
    settings.track=id
    cabin.tune(settings.band)
    if entrance>=1.:dirty=.5
    panel.queue_redraw()

func adjust(id:String,value:float) -> void:
    settings[id]=clampf(value,ControlPanel.LOW.get(id,0.),ControlPanel.HIGH.get(id,1.))
    if id=="draw":settings.curtain=settings.draw>.001
    if id=="level":settings.lamp=true
    if id=="rain":settings.weather=0
    if id in ["brightness","ui","warm","shadows"]:apply_picture()
    dirty=.5
    panel.queue_redraw()

func select_track(dest:int) -> void:
    if settings.playlist in Sound.COLLECTIONS and not Sound.COLLECTIONS[settings.playlist].has(dest):
        settings.playlist=Sound.STATION
    sound.playlist=settings.playlist
    settings.radio=true
    sound.request(dest)
    # Persist the requested ID even during a tuning fade.
    settings.track=dest
    settings.band=Sound.band_of(dest)
    panel.program=dest
    panel.notify(Sound.FM[Sound.band_of(dest)]+" FM    ·    "+Sound.TITLES[dest])
    dirty=.5
    panel.queue_redraw()

func cycle(id:String,direction:int) -> void:
    var station:=Sound.band_of(sound.wanted)
    var dest:=sound.wanted
    match id:
        "band":dest=sound.slots[posmod(station+direction,Sound.BANDS.size())]
        "track":dest=sound.next_piece(direction)
        "playlist":
            settings.playlist=posmod(settings.playlist+direction,ControlPanel.CHOICES.playlist.size())
            var first:=sound.change_playlist(settings.playlist)
            if settings.playlist in Sound.COLLECTIONS:select_track(first)
        "time":
            settings.clock_delta=posmod(settings.clock_delta+direction*5,1440)
            cabin.minutes=fposmod(cabin.minutes+direction*5.,1440.)
            update_clock()
        "favorites":
            if not settings.stars and settings.saved_tracks.is_empty():
                panel.notify("Save a favourite on the Radio page.")
                return
            for i in Sound.FILES.size():
                dest=posmod(dest+direction,Sound.FILES.size())
                if Sound.saved(settings,dest):break
        _:
            settings[id]=posmod(settings[id]+direction,ControlPanel.CHOICES[id].size())
            if id in ["tone","limit","quality"]:apply_picture()
            if id=="route":cabin.route.set_region(settings.route)
    if id in ["band","track","favorites"]:
        select_track(dest)
    dirty=.5
    panel.queue_redraw()

func rest(enabled:bool) -> void:
    rider.reset_touch()
    panel.move_anchor=Vector2.ZERO
    asleep=enabled
    panel.sleeping=enabled
    panel.open("")
    sleep_clock=[-1.,900.,1800.,2700.,3600.,5400.][settings.timer] if enabled else -1.
    if not enabled:
        world.render_target_update_mode=SubViewport.UPDATE_ALWAYS
        screen.visible=true
        apply_picture()
    idle=0.
    navigation.repeating=""
    pointer=-1
    turning=false

func update_clock() -> void:
    var face:="%02d:%02d"%[int(cabin.minutes/60.),int(cabin.minutes)%60]
    if face!=panel.time_text:
        panel.time_text=face
        if panel.page=="panel":panel.queue_redraw()

func change_pose(target:int) -> void:
    panel.open("")
    panel.move_anchor=Vector2.ZERO
    pointer=-1
    turning=false
    navigation.repeating=""
    idle=4.
    selected=""
    if rider.place==target:
        aim=Passenger.DEFAULT_VIEW[target]
        view.x=wrapf(view.x-aim.x,-180.,180.)+aim.x
        zoom=0.
    if target==Passenger.AISLE and rider.place in [Passenger.LIBRARY,Passenger.CAFE]:
        rider.aisle_position=Vector2(-3.382 if rider.place==Passenger.LIBRARY else 3.382,2.54)
    rider.request(target)

func command(action:String) -> void:
    if leaving:return
    if benchmark.active and action=="quit":benchmark.close()
    panel.hints=0
    match action:
        "lamp","radio","hints","sound_off","recline","door","ceiling","bedside","blanket","stats","grain":
            if action=="grain":grade.set_shader_parameter("grain",not settings.grain)
            settings[action]=not settings[action]
            dirty=.5
            panel.keyboard_help=settings.hints
            if action=="hints" and panel.page=="":panel.hints=2.
            if action=="door":sound.play_effect("door")
            if action=="blanket":sound.play_effect("cloth")
        "lounge":change_pose(Passenger.PANORAMA)
        "journey":change_pose(Passenger.SEAT if cabin.in_lounge else Passenger.PANORAMA)
        "reading":change_pose(Passenger.LIBRARY)
        "cafe":change_pose(Passenger.CAFE)
        "aisle":change_pose(Passenger.AISLE)
        "stand":change_pose(Passenger.WALK)
        "toggle_walk":
            if rider.standing():change_pose(rider.nearest_seat())
            else:change_pose(Passenger.AISLE if cabin.in_lounge else Passenger.WALK)
        "library":
            if panel.page=="library":panel.back()
            else:panel.open("library")
        "seat":change_pose(Passenger.SEAT)
        "bed":change_pose(Passenger.BED)
        "tea":
            panel.open("")
            if cabin.in_lounge:
                if rider.place!=Passenger.PANORAMA:change_pose(Passenger.PANORAMA)
                cabin.lounge.sip_time=0.
            elif cabin.pour_time>=2.75:
                cabin.pour_time=0.
                sound.play_effect("tea")
        "wipe":
            if panel.page=="panel":
                var bay:=roundf(camera.position.x/Sleeper.Lounge.BAY)*Sleeper.Lounge.BAY if cabin.in_lounge else 0.
                rider.pane=Vector2(bay,1.31)
            panel.open("")
            cabin.wipe(rider.pane)
            sound.play_effect("cloth")
        "clock":cycle("time",1)
        "curtain":adjust("draw",0. if settings.draw>.5 else 1.)
        "shuffle":
            settings.shuffle=not settings.shuffle
            sound.set_shuffle(settings.shuffle,sound.wanted)
            dirty=.5
        "star":
            var fav_id:=panel.cursor_track() if panel.page=="library" else sound.wanted
            if fav_id<Sound.EARLIER.size():settings.stars^=1<<fav_id
            elif Sound.saved(settings,fav_id):settings.saved_tracks.erase(Sound.FILES[fav_id])
            else:settings.saved_tracks.append(Sound.FILES[fav_id])
            dirty=.5
        "rain":adjust("rain",0. if settings.rain>=.94 else (1. if settings.rain>=.61 else (.68 if settings.rain>=.26 else .29)))
        "centre":
            change_pose(Passenger.SEAT)
        "tune":cycle("band",1)
        "volume":
            panel.open("panel")
            panel.tab=2
            panel.selected=panel.rows().find("music")
        "menu":
            rider.reset_touch()
            panel.move_anchor=Vector2.ZERO
            if panel.page=="":panel.open("panel")
            else:panel.back()
        "read":panel.open(["ticket","paper","guide","card","pages"][settings.print])
        "books","pages":show_books()
        "ticket","paper","guide","card","controls","calibrate":
            if panel.page==action:panel.back()
            else:panel.open(action)
        "benchmark":
            reader.narrator.pause(true)
            benchmark.start()
        "full":
            var full:=DisplayServer.window_get_mode()!=DisplayServer.WINDOW_MODE_WINDOWED
            DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
        "sleep":rest(true)
        "quit":
            if reader.visible or panel.from_book:reader.leave()
            panel.from_book=false
            if not test_mode and dirty>=0.:write_settings(FILE)
            leaving=true
            panel.open("")
    panel.queue_redraw()

func menu_action(event:InputEvent) -> String:
    if event is InputEventJoypadButton:
        match event.button_index:
            JOY_BUTTON_START:return "menu"
            JOY_BUTTON_BACK:return "radio" if reader.visible or panel.from_book else "ticket"
            JOY_BUTTON_B:return "back"
            JOY_BUTTON_A:return "accept"
    elif event is InputEventKey:
        match event.keycode:
            KEY_ESCAPE:return "escape"
            KEY_T:return "ticket"
            KEY_M:return "library"
            KEY_B:return "books"
            KEY_ENTER,KEY_SPACE:return "accept"
            KEY_TAB:if panel.page=="" or reader.visible:return "menu"
            KEY_R:if reader.visible or panel.from_book:return "radio"
    elif event is InputEventScreenTouch:return "pointer"
    elif event is InputEventMouseButton:
        if event.button_index==MOUSE_BUTTON_RIGHT:return "menu"
        if event.button_index==MOUSE_BUTTON_LEFT:return "pointer"
    return ""

func mirrored_press(action:String,event:InputEvent) -> bool:
    if menu_echo_left<=0. or action=="":return false
    # A native finger landing on the restored page is a new gesture. Keep
    # filtering synthetic desktop clicks generated by the same Back press.
    if reader.visible and event is InputEventScreenTouch and menu_trigger=="escape":return false
    if action==menu_trigger:
        if action=="pointer":return event.position.distance_to(menu_point)<28.
        if action=="back":return event.device!=menu_device
        return true
    # Esc may be bound to Start or to B. A desktop layout can also send a
    # click for A, including a click just outside the newly opened panel.
    if action in ["menu","ticket","radio","escape"] and menu_trigger in ["menu","ticket","radio","escape"]:return true
    if (action=="back" and menu_trigger=="escape") or (action=="escape" and menu_trigger=="back"):return true
    if action=="pointer":return menu_trigger in ["accept","menu","escape","ticket","radio"]
    if menu_trigger=="pointer":return action in ["accept","menu","escape"]
    return false

func pause_phone_prefetch() -> void:
    if is_instance_valid(phone_pair):phone_pair.pages.stop(false)

func toggle_phone_sharing() -> void:
    if benchmark.active or leaving:return
    var message:="Start the phone pairing launcher first."
    if is_instance_valid(phone_pair):message=phone_pair.toggle_sharing()
    if reader.visible:
        if reader.parallel.active:
            reader.parallel.notice=message
            reader.parallel.queue_redraw()
        else:reader.message(message)
    else:panel.notify(message)

func _input(event:InputEvent) -> void:
    if leaving:return
    if event is InputEventKey and event.keycode==KEY_F8:
        if event.pressed and not event.echo:toggle_phone_sharing()
        return
    if event is InputEventJoypadButton:
        var button:=Vector2i(event.device,event.button_index)
        if not event.pressed:held_buttons.erase(button)
        elif held_buttons.has(button):return
        else:held_buttons[button]=true
    elif event is InputEventKey and event.echo and event.keycode in [KEY_ENTER,KEY_SPACE,KEY_TAB]:
        return
    if benchmark.active:
        benchmark.handle(event)
        return
    var context:=panel.page
    if reader.visible:context="page" if reader.mode=="page" and not reader.parallel.active else "reader"
    if navigation.filter(event,context,context=="panel" and ControlPanel.STEPS.has(panel.current())):return
    var action:=menu_action(event)
    if event.is_pressed() and action!="":
        if event.device==InputEvent.DEVICE_ID_EMULATION and action=="pointer":return
        if mirrored_press(action,event):return
        # A distinct new press (e.g. starring a track) ends the previous pair.
        menu_echo_left=0.
    var before:=panel.page
    var was_shuffled:bool=settings.shuffle
    if reader.visible:
        if event is InputEventJoypadButton and event.pressed:
            panel.pad=true
            panel.touch=false
        elif event is InputEventScreenTouch:
            panel.touch=true
            panel.pad=false
        elif event is InputEventKey or event is InputEventMouseButton:
            panel.pad=false
            panel.touch=false
        if not book_look_event(event):reader.handle(event)
    else:
        route_input(event)
        if panel.from_book and panel.page=="" and not asleep and not leaving:resume_book()
    if panel.page!=before or (settings.shuffle!=was_shuffled and action in ["accept","pointer"]):
        navigation.repeating=""
        menu_echo_left=MENU_ECHO_SECONDS
        menu_trigger=action
        menu_device=event.device
        if action=="pointer":menu_point=event.position

func book_look_event(event:InputEvent) -> bool:
    # The origin of a drag owns it until release, even across the page edge.
    if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
        reader.words.pad_device=event.device
        return true
    if (reader.words.modal() or reader.parallel.active or reader.parallel.gesture!="") and not event is InputEventJoypadMotion:return false
    if not reader.live_view() or event.device==InputEvent.DEVICE_ID_EMULATION:return false
    if event is InputEventJoypadMotion:
        if absf(event.axis_value)>settings.deadzone:pad_id=event.device
        return true
    if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
        if reader.layout.sheet.has_point(event.position):return false
        zoom_view(3. if event.button_index==MOUSE_BUTTON_WHEEL_UP else -3.)
        return true
    if event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT):
        var id:int=event.index+1 if event is InputEventScreenTouch else 0
        if event.pressed and pointer<0 and not reader.layout.sheet.has_point(event.position):
            pointer=id
            return true
        if not event.pressed and pointer==id:
            pointer=-1
            return true
    if event is InputEventMouseMotion or event is InputEventScreenDrag:
        var id:int=event.index+1 if event is InputEventScreenDrag else 0
        if pointer==id:
            pan_view(event.relative*(.038+settings.speed*.114))
            return true
    return false

func route_input(event:InputEvent) -> void:
    if asleep:
        if (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton or event is InputEventScreenTouch) and event.is_pressed():
            rest(false)
        return
    if event is InputEventKey and event.pressed:
        panel.touch=false
        panel.pad=false
        if panel.page!="" and NAV.has(event.keycode):
            panel.navigate(NAV[event.keycode])
        elif event.keycode==KEY_ENTER and not event.echo:
            command(hit(get_viewport().get_visible_rect().size*.5))
        elif event.keycode==KEY_TAB:
            if panel.page=="panel":panel.switch_tab(-1 if event.shift_pressed else 1)
            else:command("menu")
        elif event.keycode in [KEY_BRACKETLEFT,KEY_BRACKETRIGHT] and not event.echo:
            cycle("band",1 if event.keycode==KEY_BRACKETRIGHT else -1)
        elif event.keycode in [KEY_MINUS,KEY_EQUAL]:
            adjust("level",settings.level+(.05 if event.keycode==KEY_EQUAL else -.05))
        elif not event.echo and KEYS.has(event.keycode):command(KEYS[event.keycode])
    elif event is InputEventJoypadButton:
        if not event.pressed:return
        panel.pad=true
        panel.touch=false
        pad_id=event.device
        pad_button(event.button_index)
    elif event is InputEventJoypadMotion and absf(event.axis_value)>settings.deadzone:
        if event.axis>=JOY_AXIS_TRIGGER_LEFT and event.axis_value<.1:return
        pad_id=event.device
        panel.pad=true
        panel.touch=false
    elif event is InputEventMouseButton and event.device!=InputEvent.DEVICE_ID_EMULATION:
        panel.touch=false
        panel.pad=false
        if event.button_index==MOUSE_BUTTON_LEFT:pointer_event(event.pressed,0,event.position)
        elif event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:command("menu")
        elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
            if panel.page=="":
                zoom_view(3. if event.button_index==MOUSE_BUTTON_WHEEL_UP else -3.)
            elif panel.page=="panel":
                var i:=panel.get_row(event.position)
                if i>=0:
                    panel.selected=i
                    panel.navigate("right" if event.button_index==MOUSE_BUTTON_WHEEL_UP else "left")
    elif event is InputEventMouseMotion and event.device!=InputEvent.DEVICE_ID_EMULATION:
        if panel.pad and event.relative.length()<1.:return
        panel.pad=false
        panel.touch=false
        motion(0,event.position,event.relative)
    elif event is InputEventScreenTouch and event.device!=InputEvent.DEVICE_ID_EMULATION:
        panel.touch=true
        panel.pad=false
        if event.index==rider.touch_id and not event.pressed:
            rider.reset_touch()
            panel.move_anchor=Vector2.ZERO
            panel.queue_redraw()
        elif rider.standing() and panel.page=="" and event.pressed and event.position.x<get_viewport().get_visible_rect().size.x*.35 and event.position.y>get_viewport().get_visible_rect().size.y*.38:
            rider.touch_id=event.index
            rider.touch_origin=event.position
            panel.move_anchor=event.position
            panel.touch_axis=Vector2.ZERO
            panel.queue_redraw()
        else:pointer_event(event.pressed,event.index+1,event.position)
    elif event is InputEventScreenDrag and event.device!=InputEvent.DEVICE_ID_EMULATION:
        if rider.touch_id==event.index:
            rider.stick=((event.position-rider.touch_origin)/79.).limit_length()
            panel.touch_axis=rider.stick
            panel.queue_redraw()
        else:motion(event.index+1,event.position,event.relative)

func pad_button(button:int) -> void:
    if button not in PAD_NAV or button==JOY_BUTTON_A:navigation.repeating=""
    if panel.page!="":
        if button in [JOY_BUTTON_B,JOY_BUTTON_START,JOY_BUTTON_BACK]:panel.back()
        elif panel.page=="library" and button==JOY_BUTTON_X:command("star")
        elif panel.page=="panel" and button in [JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
            panel.switch_tab(1 if button==JOY_BUTTON_RIGHT_SHOULDER else -1)
        elif PAD_NAV.has(button):
            panel.navigate(PAD_NAV[button])
    elif PAD_KEYS.has(button):command(PAD_KEYS[button])
    elif button==JOY_BUTTON_A:command(hit(get_viewport().get_visible_rect().size*.5))
    elif button in [JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]:cycle("band",1 if button==JOY_BUTTON_DPAD_RIGHT else -1)
    elif button in [JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN]:adjust("level",settings.level+(.1 if button==JOY_BUTTON_DPAD_UP else -.1))

func pointer_event(pressed:bool,index:int,pos:Vector2) -> void:
    idle=0.
    if pressed and pointer==-1:
        pointer=index
        origin=pos
        turning=false
        scene_press=panel.page==""
        if not scene_press:panel.press(pos)
        elif pos.distance_to(get_viewport().get_visible_rect().size-Vector2(51.,49.))<43.:
            pressed_id="menu"
        else:pressed_id=hit(pos)
    elif not pressed and pointer==index:
        if not turning and scene_press and panel.page=="" and pos.distance_to(origin)<9.:command(pressed_id)
        panel.moving=-1
        turning=false
        pointer=-1

func motion(index:int,pos:Vector2,relative:Vector2) -> void:
    idle=0.
    if panel.page!="":
        panel.motion(pos)
    elif pointer==index and scene_press:
        if pos.distance_to(origin)>6.:turning=true
        if turning:
            if pressed_id=="volume":
                adjust("music",settings.music+(relative.x-relative.y)*.006)
            elif pressed_id=="tune":
                var diff:=pos.x-origin.x+origin.y-pos.y
                if absf(diff)>37.:
                    cycle("band",1 if diff>0 else -1)
                    origin=pos
            else:aim+=relative*(.038+settings.speed*.114)
    else:
        var target:=hit(pos)
        if target!=selected:
            selected_age=0.
            selected=target

func project(point:Vector3) -> Vector2:
    return camera.unproject_position(point)*get_viewport().get_visible_rect().size/Vector2(world.size)

func hit(pos:Vector2) -> String:
    var ray:=camera.project_ray_normal(pos*Vector2(world.size)/get_viewport().get_visible_rect().size)
    return rider.hit(camera,ray,cabin,curtain)

func filtered(stick:Vector2) -> Vector2:
    var amount:=clampf(inverse_lerp(settings.deadzone,1.,stick.length()),0.,1.)
    return stick.normalized()*pow(amount,1.5)

func look(dt:float) -> void:
    var motion_input:=Vector2.ZERO
    var reading:=reader.live_view()
    if panel.page=="" or reading:
        var keys:=Vector2(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),
            float(Input.is_key_pressed(KEY_S))-float(Input.is_key_pressed(KEY_W)))
        var direction:=keys
        if not reading:
            motion_input=keys+rider.stick
            direction=Vector2(float(Input.is_key_pressed(KEY_RIGHT))-float(Input.is_key_pressed(KEY_LEFT)),
                float(Input.is_key_pressed(KEY_DOWN))-float(Input.is_key_pressed(KEY_UP)))
        if pad_id>=0:
            controller_look=Vector2.ZERO
            for axis in [JOY_AXIS_RIGHT_X,JOY_AXIS_LEFT_X]:
                if reading and axis==JOY_AXIS_LEFT_X:continue
                var stick:=filtered(Vector2(Input.get_joy_axis(pad_id,axis),Input.get_joy_axis(pad_id,axis+1)))
                if axis==JOY_AXIS_LEFT_X and rider.standing():motion_input+=stick
                else:controller_look+=stick
            var trigger:=Input.get_joy_axis(pad_id,JOY_AXIS_TRIGGER_RIGHT)-Input.get_joy_axis(pad_id,JOY_AXIS_TRIGGER_LEFT)
            if absf(trigger)>.1:zoom_view(dt*21.*trigger)
            direction+=controller_look
            if not reading and panel.pad and (controller_look.length_squared()>.0004 or absf(trigger)>.1 or motion_input.length_squared()>.001):
                idle=0.
                selected=hit(get_viewport().get_visible_rect().size*.5)
                selected_age=1.
        pan_view(-direction.limit_length(1.)*dt*(20.+settings.speed*106.))
    elif panel.page=="panel":
        var repeated:=navigation.repeat_step(dt)
        if repeated!="":panel.navigate(repeated)
    if rider.place!=rider.next:
        rider.cover=move_toward(rider.cover,1.,dt*4.)
        if rider.cover>=1.:
            rider.place=rider.next
            aim=Passenger.DEFAULT_VIEW[rider.place]
            view=aim
            zoom=0.
            cabin.change_room(rider.place>=Passenger.PANORAMA)
            panel.lounge=cabin.in_lounge
            panel.standing=rider.standing()
            panel.selected=0
            if rider.place==Passenger.AISLE and rider.aisle_position.x>.54:
                aim.x=58.
                view=aim
            if settings.hints:panel.hints=3.4
            if rider.place==Passenger.BED:sound.play_effect("cloth")
    else:rider.cover=move_toward(rider.cover,0.,dt*3.2)
    if absf(aim.x)>360.:
        var shift:=360.*signf(aim.x)
        aim.x-=shift
        view.x-=shift
    aim.y=clampf(aim.y,-76.,81.)
    chair=lerpf(chair,float(settings.recline and rider.place==Passenger.SEAT),1.-exp(-dt*4.))
    view=view.lerp(aim,1.-exp(-dt*14.))
    rider.move(dt,motion_input,view.x)
    if rider.stride:sound.play_effect("step")
    camera.position=rider.eye(chair)
    camera.rotation_degrees=Vector3(view.y+chair*4.,view.x,0.)
    var size:=Vector2(world.size)
    var fov:=54. if rider.place==Passenger.SEAT else 67.
    if cabin.in_lounge and not rider.standing():fov=59.
    var desired:=maxf(24.,minf(fov,rad_to_deg(2.*atan(1.41*size.y/size.x)))-zoom)
    camera.fov=desired if rider.cover>=1. else lerpf(camera.fov,desired,1.-exp(-dt*9.))
    if glass_camera.current:frame_glass()
    if panel.pad and panel.page=="" and idle<2.2:selected=hit(get_viewport().get_visible_rect().size*.5)

func screen_point(eye:Camera3D,at:Vector3) -> Vector2:
    if eye.is_position_behind(at):return Vector2(-4.,-4.)
    return eye.unproject_position(at)/Vector2(world.size)

func set_grade_pose(scene:Sleeper,eye:Camera3D,through:bool,lamp_level:float,dial_level:float,opacity:float) -> void:
    var light_at:=Vector3(-.535,1.31,.303)
    var cup_at:=Vector3(-.285,.906,.457)
    if scene.in_lounge:
        var bay:=roundf(eye.position.x/2.68)
        light_at=scene.Lounge.LAMP if bay==0 else Vector3(bay*2.68,1.121,.402)
        cup_at=scene.lounge.cup_point() if bay==0 else Vector3(bay*2.521,.866,.879)
    grade.set_shader_parameter("lamp",screen_point(eye,light_at))
    grade.set_shader_parameter("dial",screen_point(eye,scene.objects.Receiver.transform*Vector3(.37,.931,.42)))
    var tea:=screen_point(eye,cup_at)
    grade.set_shader_parameter("tea",tea)
    grade.set_shader_parameter("steam_scale",(tea.y-screen_point(eye,cup_at+Vector3.UP*.1).y)*10.)
    grade.set_shader_parameter("vapor",0. if through else (scene.warmth if not scene.in_lounge else .73))
    grade.set_shader_parameter("seconds",scene.clock)
    grade.set_shader_parameter("light",0. if through else lamp_level)
    grade.set_shader_parameter("tuned",0. if through else dial_level)
    grade.set_shader_parameter("fade",opacity)

func _process(delta:float) -> void:
    var dt:=minf(delta,.1)
    navigation.advance(delta)
    menu_echo_left=maxf(0.,menu_echo_left-dt)
    if dirty>=0.:
        dirty-=dt
        if dirty<0. and not test_mode and not write_settings(FILE):
            push_warning("Unable to save compartment preferences.")
    entrance=move_toward(entrance,0. if leaving else 1.,dt*(1.75 if leaving else .85))
    if leaving and entrance<=0.:
        if not stopped:
            stopped=true
            for voice in sound.voices:voice.stop()
            sound.action.stop()
            get_tree().create_timer(.22).timeout.connect(get_tree().quit)
        return
    sound.narration=reader.narrator.duck
    reader.narrator.limit=0. if settings.sound_off else sleep_gain*entrance
    if benchmark.active:
        benchmark.tick(Time.get_ticks_usec())
        sound.mix_to(dt,settings,rain,curtain,radio,0. if settings.sound_off else 1.,cabin.route,false)
        return
    if asleep and sleep_clock>=0.:
        sleep_clock=maxf(0.,sleep_clock-delta)
        if sleep_clock==0. and reader.narrator.running:reader.narrator.stop("Sleep timer ended")
    var mask:=move_toward(panel.transition,float(asleep),dt*1.18)
    if mask!=panel.transition:
        panel.transition=mask
        panel.queue_redraw()
        if mask>=1.:
            screen.visible=false
            world.render_target_update_mode=SubViewport.UPDATE_DISABLED
            apply_picture()
    if asleep and sleep_clock>=0.:sleep_gain=smoothstep(0.,45.,sleep_clock)
    else:sleep_gain=move_toward(sleep_gain,1.,dt*.43)
    lamp=move_toward(lamp,float(settings.lamp)*settings.level,dt*2.4)
    radio=move_toward(radio,float(settings.radio),dt*2.4)
    curtain=move_toward(curtain,settings.draw,dt*.59)
    rain=cabin.route.weather.advance(dt,settings.weather,settings.rain,cabin.route.rain_gain)
    var drawn:=smoothstep(0.,1.,curtain)
    var fade:=smoothstep(0.,1.,entrance)
    var off:=asleep and mask>=1.
    if not off:
        look(dt)
        var dial:float=radio*settings.dial
        cabin.furnishings(dt,settings,rider.place==Passenger.BED and settings.blanket)
        cabin.move(dt,lamp,0. if glass_camera.current else drawn,rain,dial,settings.spill)
        update_clock()
        set_grade_pose(cabin,camera,glass_camera.current,lamp,dial,fade*(1.-smoothstep(0.,1.,rider.cover)))
    sound.spatial(dt,camera,cabin,rider.place==Passenger.BED,asleep)
    sound.mix_to(dt,settings,rain,0. if cabin.in_lounge else drawn,radio,0. if settings.sound_off else fade*sleep_gain,cabin.route,asleep)
    idle+=dt
    selected_age+=dt
    var show:bool=settings.hints and idle<2.2 and selected_age>.41 and not panel.touch and not turning
    var desc:String=DESCS.get(selected,"") if show and selected!="menu" else ""
    if cabin.in_lounge and desc!="":
        if selected=="tea":desc="Sip tea"
        if selected=="seat":desc="Return to sleeper"
        if selected=="lounge":desc="Panorama seat"
    if desc!="" and panel.pad:desc="A    "+desc
    if panel.idle_label!=desc:
        panel.idle_label=desc
        panel.queue_redraw()
    panel.animate(dt,entrance<.96 or leaving or turning or asleep)
    if DisplayServer.get_name()!="headless":
        var hide:=asleep or (panel.page=="" and (idle>3. or turning or panel.pad))
        var mode:=Input.MOUSE_MODE_HIDDEN if hide else Input.MOUSE_MODE_VISIBLE
        if mode!=Input.mouse_mode:Input.mouse_mode=mode
