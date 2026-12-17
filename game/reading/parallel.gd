extends Control
## The shaped word under each end of the gesture defines an EPUB character range.
const EngineWorker=preload("res://reading/translation.gd")
const Lexicon=preload("res://reading/lexicon.gd")
const GOLD=Color("d7a86a")
const IVORY=Color("e3d3b4")
const SAGE=Color("94b4a6")
const HOLD=.38
@onready var r=get_parent()
var engine:=EngineWorker.new()
var active:=false
var gesture:=""
var held:=0.
var finger:=-1
var start:=Vector2.ZERO
var first:={}
var last:={}
var whole:=false
var dragging:=false
var source:=""
var anchor:=0
var full:=false
var passage_index:=0
var part_index:=0
var segments:=[]
var targets:=[]
var face:Font
var left:=TextParagraph.new()
var right:=TextParagraph.new()
var adjust_mode:=0
var scroll:=0
var limit:=0
var panel:=Rect2()
var notice:=""

func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter=Control.MOUSE_FILTER_IGNORE
    resized.connect(func():
        if active:typeset())

func _exit_tree() -> void:
    engine.clear_job()

func cancel_drag() -> void:
    gesture=""
    dragging=false
    whole=false
    held=0.
    first={}
    last={}
    queue_redraw()

func close() -> void:
    if active and r.narrator.sample:r.narrator.stop()
    cancel_drag()
    engine.clear_job()
    if not active:return
    active=false
    adjust_mode=0
    source=""
    segments=[]
    targets=[]
    left.clear()
    right.clear()
    r.art.show()
    r.words.show()
    r.backdrop_changed.emit()
    queue_redraw()

func point() -> Dictionary:
    var word:Dictionary=r.words.selected
    if word.is_empty():return {}
    return {"a":word.offset,"b":word.offset+word.word.length(),"base":word.line.block.start}

func tick(dt:float) -> void:
    if active:
        if engine.poll():typeset()
        return
    if gesture=="":return
    held+=dt
    r.words.lifetime=5.
    if held>=HOLD and not dragging:
        dragging=true
        queue_redraw()
    if gesture=="pad" and not r.words.selected.is_empty() and point()!=last:
        last=point()
        dragging=true
        queue_redraw()

func begin(kind:String,pos:Vector2,id:int) -> bool:
    if gesture!="":return true
    if kind!="pad":
        if not r.layout.sheet.has_point(pos) or r.press_at(pos)!="lookup":return false
    elif not r.words.pad or r.words.selected.is_empty():return false
    gesture=kind
    held=0.
    first=point()
    last=first
    start=pos
    finger=id
    return true

func move(pos:Vector2) -> void:
    if gesture=="mouse" and pos.distance_to(start)>5.:dragging=true
    if not dragging:return
    r.words.hover(pos)
    if r.words.selected:last=point()
    queue_redraw()

func finish(pos:Vector2) -> void:
    var kind:=gesture
    if kind!="pad":move(pos)
    var delta:=pos-start
    if dragging:
        var a:=mini(first.a,last.a)
        var b:=maxi(first.b,last.b)
        var paragraph:=whole
        var base:int=first.base
        cancel_drag()
        if paragraph:open_paragraph(base)
        else:selection(a,b)
    else:
        cancel_drag()
        if kind=="touch" and absf(delta.x)>48.:r.act("prev" if delta.x>0 else "next")
        elif kind!="touch" or delta.length()<28.:r.act("lookup")

func capture(event:InputEvent) -> bool:
    if r.mode!="page" or r.words.modal():return false
    if active:
        if event is InputEventScreenTouch and event.device!=InputEvent.DEVICE_ID_EMULATION:
            if event.pressed:
                finger=event.index
                start=event.position
            elif event.index==finger:
                finger=-1
                if start.distance_to(event.position)<28.:action(tap(event.position))
                elif absf(start.y-event.position)>36.:action("down" if event.position.y<start.y else "up")
            return true
        if event is InputEventMouseButton and event.pressed and event.device!=InputEvent.DEVICE_ID_EMULATION:
            match event.button_index:
                MOUSE_BUTTON_LEFT:action(tap(event.position))
                MOUSE_BUTTON_RIGHT:action("back")
                MOUSE_BUTTON_WHEEL_UP:action("up")
                MOUSE_BUTTON_WHEEL_DOWN:action("down")
            return true
        return event is InputEventMouseMotion
    if gesture!="" and event is InputEventJoypadButton and event.pressed:
        if event.button_index==JOY_BUTTON_Y:
            whole=true
            dragging=true
            queue_redraw()
            return true
        if event.button_index==JOY_BUTTON_B:
            cancel_drag()
            return true
    if event is InputEventJoypadButton and event.button_index==JOY_BUTTON_A:
        if event.pressed:return begin("pad",Vector2.ZERO,event.device)
        if gesture=="pad" and finger==event.device:
            finish(Vector2.ZERO)
            return true
    if event.device==InputEvent.DEVICE_ID_EMULATION:return false
    if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
        if event.pressed:return begin("mouse",event.position,0)
        if gesture=="mouse":
            finish(event.position)
            return true
    if event is InputEventScreenTouch:
        if event.pressed:return begin("touch",event.position,event.index)
        if gesture=="touch" and event.index==finger:
            finish(event.position)
            return true
    if (event is InputEventMouseMotion and gesture=="mouse") or (event is InputEventScreenDrag and gesture=="touch" and event.index==finger):
        move(event.position)
        return true
    return false

func blocks() -> Array:return r.book.sections[r.chapter].blocks

func selection(a:int,b:int) -> void:
    var lines:=PackedStringArray()
    for block in blocks():
        if block.start>=b:break
        if block.start+block.text.length()<=a:continue
        lines.append(block.text.substr(maxi(0,a-block.start),b-maxi(a,block.start)))
    if lines.is_empty():return
    display("\n".join(lines),a,false)

func open_paragraph(at:int=-1) -> void:
    if at<0:at=r.offset
    passage_index=0
    for i in blocks().size():
        if blocks()[i].start>at:break
        passage_index=i
    segment()
    part_index=0
    for i in segments.size():
        if segments[i].offset<=at:part_index=i
    show_segment()

func segment() -> void:
    segments=[]
    var block:Dictionary=blocks()[passage_index]
    var text:String=block.text
    var pos:=0
    while pos<text.length():
        var n:=mini(text.length()-pos,850)
        if text.length()-pos>n:
            var part:=text.substr(pos,n)
            var stop:=part.rfind(". ")
            if stop<300:stop=part.rfind(" ")
            if stop>0:n=stop+1
        segments.append({"text":text.substr(pos,n).strip_edges(),"offset":block.start+pos})
        pos+=n

func show_segment() -> void:
    var item:Dictionary=segments[part_index]
    r.jump(r.chapter,item.offset)
    display(item.text,item.offset,true)

func advance(step:int) -> void:
    if not full:
        open_paragraph(anchor)
        return
    if part_index+step>=0 and part_index+step<segments.size():
        part_index+=step
    else:
        var to:=passage_index+step
        if to<0 or to>=blocks().size():
            if r.chapter+step<0 or r.chapter+step>=r.book.sections.size():
                notice="Beginning of book" if step<0 else "End of book"
                queue_redraw()
                return
            r.chapter+=step
            to=0 if step>0 else blocks().size()-1
        passage_index=to
        segment()
        part_index=0 if step>0 else segments.size()-1
    show_segment()

func display(value:String,at:int,expanded:bool) -> void:
    cancel_drag()
    r.words.reset()
    r.words.hide()
    r.art.hide()
    if r.narrator.sample:r.narrator.stop()
    else:r.narrator.pause(true)
    active=true
    source=value
    anchor=at
    full=expanded
    notice=""
    r.backdrop_changed.emit()
    r.manual_translation_started.emit()
    engine.request(r.save_path,r.book.id,r.chapter,source)
    typeset()

func save_passage() -> void:
    if engine.result=="":return
    var desk=r.words
    desk.card={"word":source.left(36)+("…" if source.length()>36 else ""),"lang":3,
        "parallel":engine.key,"body":engine.result,"context":source,"title":r.book.title,
        "section":r.book.sections[r.chapter].title,"chapter":r.chapter,
        "offset":anchor,"id":r.book.id,"date":Time.get_date_string_from_system()}
    var count:int=desk.saved.size()
    desk.toggle()
    notice="Could not save" if count==desk.saved.size() else ("Saved in Vocabulary" if count<desk.saved.size() else "Removed from Vocabulary")
    desk.card={}
    queue_redraw()

func action(cmd:String) -> bool:
    if not active:return false
    if cmd in ["close","menu","radio"]:return false
    match cmd:
        "narrate","speak_zh":
            if r.narrator.sample:r.narrator.stop()
            elif cmd=="narrate":r.narrator.preview(source,r.narrator.language())
            elif engine.result!="":r.narrator.preview(engine.result,2)
        "back":close()
        "ok":
            if full:close()
            else:open_paragraph(anchor)
        "mark":save_passage()
        "center","share_phone":
            r.share_requested.emit()
        "engine":
            engine.preferred="Argos" if engine.engine_name=="Hy-MT3" else "Hy-MT3"
            notice=""
            r.manual_translation_started.emit()
            engine.request(r.save_path,r.book.id,r.chapter,source)
            typeset()
        "pane":
            adjust_mode=(adjust_mode+1)%4
            notice=""
        "next","prev":advance(1 if cmd=="next" else -1)
        "up","down":scroll=clampi(scroll+(1 if cmd=="down" else -1),0,limit)
        "left","right","narrower","wider","en-","en+","zh-","zh+","focus":
            if adjust_mode==3 and cmd in ["left","right"]:
                return action("engine")
            var key:="split" if cmd in ["left","right"] else ("english" if cmd.begins_with("en") else "chinese")
            if cmd=="focus":key="glass"
            elif key=="split":key=["split","english","chinese"][adjust_mode]
            r.adjust(key,1 if cmd in ["right","wider","en+","zh+","focus"] else -1)
            typeset()
    queue_redraw()
    return true

func typeset() -> void:
    if not face:face=Lexicon.font(ThemeDB.fallback_font)
    scroll=0
    var w:=size.x-96.
    var mid:=roundf(w*(.4+r.prefs.split*.05))
    var chinese:=engine.result
    if chinese=="":chinese=engine.error if engine.error!="" else "Translating on this device…"
    for col in [left,right]:
        col.clear()
        col.width=(mid if col==left else w-mid)-68.
        col.break_flags=TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE
        col.add_string(source if col==left else chinese,r.Layout.SERIF if col==left else face,18+(r.prefs.english if col==left else r.prefs.chinese)*2)
    var count:=maxi(left.get_line_count(),right.get_line_count())
    var h:=minf(size.y-92.,maxf(340.,196.+line_step()*count))
    panel=Rect2(48,roundf((size.y-h)*.5),w,h)
    limit=maxi(0,count-int((h-196.)/line_step()))
    queue_redraw()

func line_step() -> float:
    return ceilf((18+maxi(r.prefs.english,r.prefs.chinese)*2)*1.53)

func tap(at:Vector2) -> String:
    for t in targets:
        if t.box.has_point(at):return t.action
    return "" if panel.has_point(at) else "back"

func label(x:float,y:float,text:String,width:float,color:Color=IVORY,pt:int=17) -> void:
    draw_string(face,Vector2(x,y),text,HORIZONTAL_ALIGNMENT_LEFT,width,pt,color)

func button(x:float,y:float,w:float,title:String,cmd:String) -> void:
    var rect:=Rect2(x,y,w,39.)
    targets.append({"action":cmd,"box":Rect2(panel.position+rect.position,rect.size)})
    draw_rect(rect,Color("152324"))
    draw_string(face,Vector2(x,y+26),title,HORIZONTAL_ALIGNMENT_CENTER,w,16,GOLD)

func highlight() -> void:
    var a:=mini(first.a,last.a)
    var b:=maxi(first.b,last.b)
    var ts:=TextServerManager.get_primary_interface()
    for row in r.layout.pages[r.page]:
        if whole and row.block.start!=first.base:continue
        var span:Vector2i=row.p.get_line_range(row.n)
        var lo:=span.x if whole else maxi(span.x,a-row.block.start)
        var hi:=span.y if whole else mini(span.y,b-row.block.start)
        if lo>=hi:continue
        for v in ts.shaped_text_get_selection(row.p.get_line_rid(row.n),lo,hi):
            var pos:Vector2=r.layout.sheet.position+Vector2(r.layout.inset+v.x,row.y)
            draw_rect(Rect2(pos,Vector2(v.y-v.x,row.p.get_line_ascent(row.n)+row.p.get_line_descent(row.n))),Color(.94,.65,.26,.24))

func _draw() -> void:
    targets=[]
    if dragging:highlight()
    if not active:return
    self_modulate=Color.WHITE*(r.prefs.light*.1)
    self_modulate.a=1.
    var w:=panel.size.x
    var h:=panel.size.y
    var mid:=left.width+68.
    if r.full_black():draw_rect(Rect2(Vector2.ZERO,size),Color.BLACK)
    draw_set_transform(panel.position)
    draw_rect(Rect2(0,0,w,h),Color("081113df") if r.prefs.glass and not r.full_black() else Color.BLACK)
    draw_rect(Rect2(0,0,w,2),GOLD)
    draw_line(Vector2(mid,22),Vector2(mid,h-108),Color("435047"))
    label(32,42,"ENGLISH    /    "+("PARALLEL READING" if full else "SELECTION"),mid-154,SAGE,15)
    label(mid+32,42,"简体中文    /    OFFLINE",w-mid-154,SAGE,16)
    for side in [0,1]:
        var prefix:="en" if side==0 else "zh"
        var x:float=mid if side==0 else w
        button(x-121,15,43,"−",prefix+"-")
        button(x-72,15,43,"+",prefix+"+")
        var col:=left if side==0 else right
        var y:=76.
        for i in range(scroll,col.get_line_count()):
            if y+line_step()>h-120.:break
            col.draw_line(get_canvas_item(),Vector2(32 if side==0 else mid+32,y),i,IVORY)
            y+=line_step()
    draw_line(Vector2(30,h-104),Vector2(w-30,h-104),Color("435047"))
    var status:=notice
    if status=="":status="Local memory" if engine.cached else ("Machine translation" if engine.result!="" else "English → Chinese")
    label(32,h-77,engine.engine_name+" · "+status,265,SAGE,15)
    targets.append({"action":"engine","box":Rect2(panel.position+Vector2(30,h-101),Vector2(265,35))})
    label(310,h-77,"L3   ·   ‹  "+["Columns","English size","Chinese size","Engine"][adjust_mode]+"  ›",212,SAGE,15)
    button(535,h-101,175,"R3  Stop sharing" if r.phone_shared else "R3  Share phone","share_phone")
    if w>950:
        button(722,h-101,102,"N   Listen","narrate")
        button(832,h-101,105,"Mandarin","speak_zh")
    if limit:label(w-180,h-77,"Scroll   %d / %d"%[scroll+1,limit+1],168,SAGE,15)
    var y:=h-60.
    button(30,y,119,"LB   Previous","prev")
    button(157,y,111,"Next   RB","next")
    button(294,y,45,"‹","left")
    button(345,y,45,"›","right")
    button(406,y,45,"↑","up")
    button(457,y,45,"↓","down")
    button(525,y,122,"Y   Glass" if not r.prefs.glass else "Y   Black","focus")
    var saved:bool=r.words.saved.any(func(item):return item.get("parallel")==engine.key)
    button(w-476,y,163,"X   Remove" if saved else "X   Save","mark")
    button(w-304,y,160,"A   Resume" if full else "A   Paragraph","ok")
    button(w-136,y,106,"B   Close","back")
