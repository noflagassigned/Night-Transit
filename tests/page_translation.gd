extends SceneTree
const Page=preload("res://reading/page_translation.gd")

class FakeWorker extends RefCounted:
    var pid:=-1
    var result:=""
    var error:=""
    var preferred:=""
    var engine_name:="Hy-MT3"
    var fail_count:=0
    var calls:=0
    var fail_hy:=false
    func clear_job() -> void:pid=-1
    func poll() -> bool:return true
    func request(_state:String,_book:String,_chapter:int,source:String) -> void:
        calls+=1
        engine_name="Argos" if preferred=="Argos" else "Hy-MT3"
        result=""
        error=""
        if fail_count>0 or (fail_hy and engine_name=="Hy-MT3"):
            fail_count=maxi(0,fail_count-1)
            error="Translation timed out."
        else:result="译文："+source

class ReaderFixture extends RefCounted:
    var parallel={"active":false,"engine":{"pid":-1,"preferred":""}}
    var save_path:="unused"
    var book={"id":"book"}
    var chapter:=0

func _initialize() -> void:
    var text:="A quiet night. ".repeat(300)
    var chunks:=Page.split_text(text)
    assert(chunks.size()>1)
    for chunk in chunks:assert(chunk.length()<=Page.CHUNK and not chunk.is_empty())
    assert(Page.split_text(" \n ").is_empty())
    assert(Page.page_key("a",0,"page","Argos")!=Page.page_key("a",0,"page","Hy-MT3"))
    assert(Page.page_key("a",0,"page","Argos")!=Page.page_key("a",1,"page","Argos"))
    var scheduler:=Page.new()
    var fake:=FakeWorker.new()
    scheduler.worker=fake
    var r:=ReaderFixture.new()
    # First three pages succeed; prefetch for fourth fails, then recovers.
    for n in range(3):
        for i in range(6):
            scheduler.tick(r,str(n),str(n+1),"page "+str(n),"page "+str(n+1),n*10000+i*1000)
        assert(scheduler.view(str(n)).done and not scheduler.view(str(n)).error)
    fake.fail_count=1
    for i in range(12):scheduler.tick(r,"long","4",text.left(650),"page 4",40000+i*1000)
    assert(scheduler.view("long").done and not scheduler.view("long").error)
    # Exhaust retries on a page, still allow the following page to translate.
    scheduler.stop()
    fake.fail_count=3
    for i in range(14):scheduler.tick(r,"bad","good","short failed page","next page",60000+i*1000)
    assert(scheduler.view("bad").error and scheduler.view("good").done and not scheduler.view("good").error)
    scheduler.tick(r,"good","later","next page","later page",80000)
    assert(scheduler.view("good").done)
    scheduler.stop()
    fake.fail_hy=true
    for i in range(16):scheduler.tick(r,"fallback","","A short sentence.","",90000+i*1000)
    assert(scheduler.view("fallback").done and not scheduler.view("fallback").error)
    assert(scheduler.view("fallback").used_argos and scheduler.view("fallback").text!="")
    assert(fake.engine_name=="Argos")
    print("PASS automatic Argos fallback after repeated Hy-MT3 failure")
    print("Page translation split/cache identity checks passed.")
    print("PASS page retry, chunk splitting and recovery after failed page")
    quit()
