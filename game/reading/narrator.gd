extends Node
## Book offsets are Unicode character positions in the original EPUB.
## Only commit the current sentence when playback actually begins.
const Speech=preload("res://reading/speech.gd")
const LocalTranslator=preload("res://reading/translation.gd")
const ROWS=["Play","From this page","Sentence","Paragraph","Listen by the window","Bedtime","Language","Voice","Mandarin voice","Preview voice","Speed","Volume","Highlight","Stop after","Engine","Stop narration"]
const LANG=["Book language","English","Spanish","Mandarin","English → Mandarin","English + Mandarin"]
const VOICES=[[3,16,21,26],[28,29],[47,50]]
const NAMES=[["Heart · US","Michael · US","Emma · UK","George · UK"],["Dora","Alex"],["Xiaoxiao","Yunxi"]]
const DEMOS=["The last train crosses the river. Rain settles on the glass.","El último tren cruza el río. Llueve sobre la ciudad.","末班车驶过大桥。雨水轻轻落在车窗上。"]
const SPEED=[.75,.85,.95,1.,1.1,1.2,1.35,1.5]
const LIMITS={"language":5,"english_voice":3,"spanish_voice":1,"mandarin_voice":1,"rate":7,"volume":10,"highlight":1,"chapter_end":1,"system":1}
const KEYS=["english_voice","spanish_voice","mandarin_voice"]
const DEFAULTS={"language":0,"english_voice":0,"spanish_voice":0,"mandarin_voice":0,"rate":3,"volume":8,"highlight":1,"chapter_end":0,"system":0}
var prefs:=DEFAULTS.duplicate()
var saved:=[]
var bridge:=Speech.new()
var translator:=LocalTranslator.new()
var player:=AudioStreamPlayer.new()
var running:=false
var paused:=false
var sample:=false
var current:={}
var queue:=[]
var cursor:={}
var translating:=false
var gap:=0.
var status:=""
var delay:=0.
var duck:=0.
var limit:=1.
var boundary:=RegEx.create_from_string("[。！？]+[”’」』]*|[.!?]+[\"'”’)]*(?=\\s|$)")
var readable:=RegEx.create_from_string("[\\p{L}\\p{N}]")
@onready var r=get_parent()

func _ready() -> void:
    add_child(player)
    player.finished.connect(finished)

func _exit_tree() -> void:
    bridge.close()
    translator.clear_job()

func restore(item:Dictionary) -> void:
    saved=[]
    prefs=DEFAULTS.duplicate()
    var old=item.get("narration",{})
    if old is Dictionary:
        for key in LIMITS:
            if typeof(old.get(key)) in [TYPE_INT,TYPE_FLOAT]:
                prefs[key]=clampi(int(old[key]),0,LIMITS[key])
        var at=old.get("position")
        if at is Array and at.size()==2 and typeof(at[0]) in [TYPE_INT,TYPE_FLOAT] and typeof(at[1]) in [TYPE_INT,TYPE_FLOAT]:
            var ch:=int(at[0])
            if ch>=0 and ch<r.book.sections.size() and int(at[1])>=0 and int(at[1])<r.book.sections[ch].length:
                saved=[ch,int(at[1])]
    status=""

func snapshot() -> Dictionary:
    var result:=prefs.duplicate()
    result.position=saved.duplicate()
    return result

func language() -> int:
    if prefs.language>=4:return 0
    if prefs.language:return prefs.language-1
    var tag:String=r.book.get("language","en")
    return 2 if tag.begins_with("zh") else (1 if tag.begins_with("es") else 0)

func refresh() -> void:
    r.art.queue_redraw()

func stop(reason:String="") -> void:
    player.stop()
    player.stream=null
    player.stream_paused=false
    bridge.close()
    bridge.error=""
    translator.clear_job()
    queue.clear()
    current={}
    cursor={}
    gap=0.
    translating=false
    running=false
    paused=false
    sample=false
    status=reason
    refresh()

func fail(reason:String) -> void:
    stop(reason)
    if r.mode=="glance":r.go("page")
    if r.parallel.active:
        r.parallel.notice=reason
        r.parallel.queue_redraw()
    elif r.mode!="narrate":r.message(reason)

func pause(value:bool) -> void:
    if not running:return
    paused=value
    player.stream_paused=paused
    status="Paused" if paused else "Reading"
    refresh()

func block_at(ch:int,at:int) -> int:
    var blocks:Array=r.book.sections[ch].blocks
    var lo:=0
    var hi:=blocks.size()
    while lo+1<hi:
        var mid:=(lo+hi)/2
        if blocks[mid].start<=at:lo=mid
        else:hi=mid
    return lo

func cut(text:String,start:int) -> int:
    # Bound unusually long prose to fit the model, preferably at whitespace.
    var end:=mini(start+185,text.length())
    var probe:=text.substr(start,end-start+1)
    for m in boundary.search_all(probe):
        var prior:=probe.left(m.get_start()).get_slice(" ",probe.left(m.get_start()).count(" ")).to_lower()
        if m.get_string()=="." and prior in ["mr","mrs","dr","ms","prof","sr","sra","st","e.g","i.e"]:continue
        return start+m.get_end()
    if end<text.length():
        var space:=text.rfind(" ",end)
        if space>start+70:end=space+1
    return end

func phrase(ch:int,at:int) -> Dictionary:
    while ch<r.book.sections.size():
        var blocks:Array=r.book.sections[ch].blocks
        for i in range(block_at(ch,at),blocks.size()):
            var block:Dictionary=blocks[i]
            var text:String=block.text
            var a:=maxi(0,at-block.start)
            while a<text.length():
                var b:=cut(text,a)
                var value:=text.substr(a,b-a).strip_edges()
                if readable.search(value):
                    return {"chapter":ch,"at":block.start+a,"end":block.start+b,"text":value,
                        "break_after":b>=text.length(),"lang":language(),"second":false}
                a=b
        ch+=1
        at=0
    return {}

func begin(ch:int,at:int) -> void:
    stop()
    cursor=phrase(ch,at)
    if cursor.is_empty():
        fail("End of book")
        return
    running=true
    status="Preparing narration…"
    refresh()

func preview(value:String,lang:int) -> void:
    stop()
    if value.strip_edges().is_empty():return
    sample=true
    running=true
    status="Preview"
    # Long selected passages use the same safe phrase length as normal playback.
    var a:=0
    while a<value.length():
        var b:=cut(value,a)
        var text:=value.substr(a,b-a).strip_edges()
        if readable.search(text):queue.append({"text":text,"lang":lang,"break_after":false})
        a=b
    refresh()

func advance_cursor() -> void:
    if cursor.is_empty():return
    var part:=cursor.duplicate()
    queue.append(part)
    if prefs.language==5 and not part.second:
        cursor.second=true
        return
    var ch:int=cursor.chapter
    cursor=phrase(ch,cursor.end)
    if prefs.chapter_end and not cursor.is_empty() and cursor.chapter!=ch:cursor={}

func send(part:Dictionary) -> void:
    var lang:int=part.lang
    var id:int=VOICES[lang][prefs[KEYS[lang]]]
    bridge.submit({"text":part.text,"voice":id,"speed":SPEED[prefs.rate],"lang":["en","es","zh"][lang]},bool(prefs.system))
    if bridge.error!="":fail(bridge.error)

func prepare() -> void:
    if bridge.pending:
        bridge.poll()
        if bridge.error!="":
            fail(bridge.error)
            return
        if bridge.pending:return
        if bridge.audio:
            for part in queue:
                if not part.has("audio"):
                    part.audio=bridge.audio
                    bridge.audio=null
                    break
    if translating:
        if translator.pid>0 and not translator.poll():return
        translating=false
        if translator.error!="" or translator.result=="":
            fail(translator.error if translator.error!="" else "Translation unavailable.")
            return
        queue[-1].lang=2
        queue[-1].text=translator.result
        send(queue[-1])
        return
    if sample:
        for part in queue:
            if not part.has("audio"):
                send(part)
                return
    elif queue.size()<3 and not cursor.is_empty():
        advance_cursor()
        var part:Dictionary=queue[-1]
        if prefs.language==4 or part.second:
            translating=true
            r.manual_translation_started.emit()
            translator.request(r.save_path,r.book.id,part.chapter,part.text)
        else:send(part)

func play_ready() -> void:
    if queue.is_empty():
        if cursor.is_empty():stop("Finished")
        return
    if not queue[0].has("audio"):return
    current=queue.pop_front()
    if not sample:
        saved=[current.chapter,current.at]
        if r.chapter!=current.chapter or current.at<=r.layout.previous or (r.layout.following>=0 and current.at>=r.layout.following):
            r.jump(current.chapter,current.at)
        else:
            r.offset=current.at
            r.page=r.layout.locate(current.at)
            r.remember()
        status="Reading"
    player.stream=current.audio
    player.play()
    refresh()

func finished() -> void:
    gap=.43 if current.get("break_after",false) else .14
    if not queue.is_empty() and queue[0].get("chapter",0)!=current.get("chapter",0):gap=.88

func _process(dt:float) -> void:
    duck=move_toward(duck,1. if running and not paused else 0.,dt*1.6)
    if not running:return
    player.volume_db=linear_to_db(maxf(.00001,.085*prefs.volume*limit))
    if paused:return
    gap=maxf(0.,gap-dt)
    delay-=dt
    if delay<=0.:
        delay=.06
        prepare()
    if not running or gap>0. or player.playing:return
    play_ready()

func from_word(offset:int) -> void:
    var block:Dictionary=r.book.sections[r.chapter].blocks[block_at(r.chapter,offset)]
    var start:=0
    while start<block.text.length():
        var end:=cut(block.text,start)
        if block.start+end>offset:break
        start=end
    begin(r.chapter,block.start+start)

func skip(way:int,paragraph:bool) -> void:
    var ch:int=r.chapter
    var at:int=r.offset
    var blocks:Array=r.book.sections[ch].blocks
    var i:=block_at(ch,at)
    if way>0:
        var part:=phrase(ch,at)
        if part.is_empty():return
        begin(ch,blocks[i].start+blocks[i].text.length() if paragraph else part.end)
        return
    if paragraph or at<=blocks[i].start:
        if i>0:i-=1
        elif ch>0:
            ch-=1
            blocks=r.book.sections[ch].blocks
            i=blocks.size()-1
        else:
            begin(0,0)
            return
        at=blocks[i].start+blocks[i].text.length()
    var pos:int=blocks[i].start
    if not paragraph:
        while pos<at:
            var next:int=blocks[i].start+cut(blocks[i].text,pos-blocks[i].start)
            if next>=at:break
            pos=next
    begin(ch,pos)

func toggle() -> void:
    if running and not sample:pause(not paused)
    elif not saved.is_empty():begin(saved[0],saved[1])
    else:begin(r.chapter,r.layout.pages[r.page][0].offset)

func value(i:int) -> String:
    match i:
        0:return ("Resume" if paused else "Pause") if running and not sample else ("Resume saved" if saved else "Start")
        1:return "Start here"
        2,3:return "Previous   /   Next"
        4:return "Window only"
        5:return "Black   ·   "+["No timer","15 min","30 min","45 min","60 min","90 min"][r.get_parent().settings.timer]
        6:return LANG[prefs.language]
        7:return "Windows default" if prefs.system else NAMES[language()][prefs[KEYS[language()]]]
        8:return "Windows default" if prefs.system else NAMES[2][prefs.mandarin_voice]
        9:return "Listen"
        10:return "%.2f ×"%SPEED[prefs.rate]
        11:return "%d%%"%(prefs.volume*10)
        12:return "On" if prefs.highlight else "Off"
        13:return "Chapter" if prefs.chapter_end else "Book"
        14:return "Windows" if prefs.system else "Kokoro"
        _:return "Keep position"

func action(cmd:String) -> void:
    var way:=-1 if cmd in ["left","prev"] else 1
    if cmd in ["down","up"]:
        r.index=posmod(r.index+(-1 if cmd=="up" else 1),ROWS.size())
    elif cmd in ["next","prev"]:skip(way,false)
    elif cmd=="mark":toggle()
    elif cmd in ["ok","left","right"]:
        var i:int=r.index
        if i==5 and cmd!="ok":
            r.get_parent().cycle("timer",way)
            refresh()
            return
        if cmd!="ok" and i not in [2,3,6,7,8,10,11,12,13,14]:return
        match i:
            0:toggle()
            1:begin(r.chapter,r.layout.pages[r.page][0].offset)
            2,3:skip(way,i==3)
            4,5:
                if not prefs.system and not Speech.installed():
                    fail("Run Set up narration.cmd first.")
                    return
                if not running or paused or sample:toggle()
                if not running:return
                if i==4:r.go("glance")
                else:
                    r.go("page")
                    r.bedtime.emit()
            9:
                var lang:=2 if prefs.language==4 else language()
                preview(DEMOS[lang],lang)
            15:stop("Stopped")
            _:
                var key:String={6:"language",7:KEYS[language()],8:"mandarin_voice",10:"rate",11:"volume",12:"highlight",13:"chapter_end",14:"system"}[i]
                if prefs.system and i in [7,8]:return
                var resume:=running and not paused and not sample
                if key not in ["volume","highlight"]:stop()
                if key=="volume" or key=="rate":prefs[key]=clampi(prefs[key]+way,0,LIMITS[key])
                else:prefs[key]=posmod(prefs[key]+way,LIMITS[key]+1)
                if resume and not running:toggle()
                r.remember()
    refresh()
