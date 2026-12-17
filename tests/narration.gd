extends SceneTree
# Local model integration. Only use the bundled synthetic story or fixtures.
var seat
var r
var n
var errors:=0
func _initialize() -> void:run.call_deferred()

func check(ok:bool,title:String) -> void:
    if ok:print("PASS ",title)
    else:
        push_error("FAIL "+title)
        errors+=1

func wait_voice(lang:int,offset:int=-1) -> void:
    var deadline:=Time.get_ticks_msec()+85000
    while n.running and Time.get_ticks_msec()<deadline:
        if n.player.playing and n.current.lang==lang and (offset<0 or r.offset==offset):break
        await process_frame
    check(n.player.playing and n.current.get("lang")==lang and (offset<0 or r.offset==offset),"speech %d at %d • %s"%[lang,offset,n.status])

func run() -> void:
    seat=load("res://night.tscn").instantiate()
    seat.test_mode=true
    root.add_child(seat)
    seat.entrance=1.
    seat.show_books()
    r=seat.reader
    n=r.narrator
    while r.worker:await process_frame
    r.save_path="user://speech-test-%d.json"%OS.get_process_id()
    r.book=r.Shelf.load_book("res://reading/bakery.ntsample")
    r.go("page")
    r.jump(0)
    if DisplayServer.get_name()!="headless":
        # Leave the real page and audio active. Avoid dropping sub-second
        # heading clips between frames on a software-only 3D renderer.
        r.prefs.still=1
        await RenderingServer.frame_post_draw
        seat.reading_view()
    n.restore({"marks":[[0,0]]})
    check(n.saved.is_empty() and n.prefs.volume==8,"legacy save uses defaults")
    check(n.cut("Dr. Smith sat down. Tea?",0)==19 and n.cut("火车到了。你好。",0)==5,"titles and Mandarin boundaries")
    check(n.cut("a".repeat(400),0)==185,"long phrases have a bound")
    r.act("narrate")
    check(r.mode=="narrate","N opens controls")
    var first:Dictionary=n.phrase(0,0)
    var second:Dictionary=n.phrase(0,first.end)
    r.act("ok")
    await wait_voice(0,0)
    if not n.running or errors:
        quit(1)
        return
    r.act("mark")
    check(n.paused and n.player.stream_paused,"X pauses audio")
    r.act("mark")
    r.act("back")
    await wait_voice(0,second.at)
    check(n.saved==[0,second.at] and n.queue.size()<=3,"sentence anchors and bounded look-ahead")
    if DisplayServer.get_name()!="headless" and OS.get_environment("NIGHT_CAPTURES")!="":
        n.pause(true)
        await RenderingServer.frame_post_draw
        root.get_texture().get_image().save_png(OS.get_environment("NIGHT_CAPTURES")+"/following.png")
    n.stop()
    r.restore()
    n.restore(r.history[r.book.id])
    check(n.saved==[0,second.at] and not FileAccess.get_file_as_string(r.save_path).contains(second.text),"resume at last spoken sentence without storing text")
    n.skip(-1,false)
    await wait_voice(0,0)
    n.skip(1,true)
    await wait_voice(0,second.at)
    n.stop()
    var original=r.book
    r.book={"id":"synthetic","title":"Book","length":17,"sections":[
        {"blocks":[{"text":"One. Two.","start":0,"marks":[],"heading":false}],"length":10,"start":0,"chunks":[0],"title":"One"},
        {"blocks":[{"text":"Three.","start":0,"marks":[],"heading":false}],"length":7,"start":10,"chunks":[0],"title":"Two"}]}
    r.jump(0)
    n.from_word(7)
    check(n.cursor.text=="Two.","read here finds start of the selected sentence")
    n.advance_cursor()
    check(n.cursor.chapter==1,"chapter continuation")
    n.prefs.chapter_end=1
    n.begin(0,4)
    n.advance_cursor()
    check(n.cursor.is_empty(),"chapter limit stops look-ahead")
    n.stop()
    n.prefs.chapter_end=0
    r.book=original
    r.jump(0)
    var target:int=r.layout.pages[1][0].offset
    n.begin(0,target)
    await wait_voice(0,target)
    check(r.page==1,"playback follows the listening anchor to another page")
    n.preview(n.DEMOS[1],1)
    await wait_voice(1)
    n.preview(n.DEMOS[2],2)
    await wait_voice(2)
    if OS.get_environment("NIGHT_TRANSLATOR")!="":
        n.prefs.language=5
        n.begin(0,second.at)
        await wait_voice(0,second.at)
        await wait_voice(2,second.at)
        check(n.current.get("second",false),"translated response follows the same original anchor")
    r.go("narrate",4)
    r.act("ok")
    check(r.mode=="glance" and n.running,"window-only listening")
    r.act("back")
    seat.settings.timer=0
    r.index=5
    r.act("right")
    check(seat.settings.timer==1,"bedtime row adjusts the shared timer")
    r.act("ok")
    check(seat.asleep and not r.visible and n.running,"narration continues into black screen sleep")
    seat.sleep_clock=.01
    seat._process(.1)
    check(not n.running and n.bridge.pid<0 and n.bridge.folder=="" and n.translator.pid<0,"timer terminates narration and cleans up")
    seat.rest(false)
    seat.resume_book()
    r.leave()
    print("NARRATION errors=",errors)
    seat.command("quit")
    if errors:quit(1)
