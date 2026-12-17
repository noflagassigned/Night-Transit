extends SceneTree
## Synthetic book and real reader/pairing code; loopback only, no model needed.
const Reader=preload("res://reading/reader.gd")
const Phone=preload("res://phone_pair.gd")

class Host extends Node:
    var reader:Node
    var asleep:=false
    var leaving:=false
    var benchmark:Dictionary={"active":false}

func _initialize() -> void:
    run.call_deferred()

func request_json(p:Node,path:String,expected:int=200) -> Dictionary:
    var req:=HTTPRequest.new()
    root.add_child(req)
    req.timeout=5.0
    req.use_threads=true
    assert(req.request("http://"+p.host+path)==OK)
    var response:Array=await req.request_completed
    req.queue_free()
    assert(response[0]==HTTPRequest.RESULT_SUCCESS)
    assert(response[1]==expected)
    if expected!=200:return {}
    var data=JSON.parse_string(response[3].get_string_from_utf8())
    assert(data is Dictionary)
    return data

func request_html(p:Node,path:String,expected:int=200) -> String:
    var req:=HTTPRequest.new()
    root.add_child(req)
    req.timeout=5.0
    req.use_threads=true
    assert(req.request("http://"+p.host+path)==OK)
    var response:Array=await req.request_completed
    req.queue_free()
    assert(response[0]==HTTPRequest.RESULT_SUCCESS and response[1]==expected)
    return response[3].get_string_from_utf8()

func run() -> void:
    var host:=Host.new()
    root.add_child(host)
    var r:=Reader.new()
    host.reader=r
    host.add_child(r)
    r.book={"id":"test","title":"Test book","sections":[{"title":"Test chapter"}]}
    r.mode="page"
    r.show()
    # This fixture exercises network state, not drawing a shaped book.
    r.art.hide()
    r.words.hide()
    r.parallel.hide()
    r.set_process(false)
    var p:=Phone.new()
    host.add_child(p)
    p.game=host
    p.set_process(false)
    assert(p.server.listen(18737,"127.0.0.1")==OK)
    p.host="127.0.0.1:18737"
    p.key="0123456789abcdef0123456789abcdef"
    r.share_requested.connect(func():p.toggle_sharing())
    assert(not p.state().shared)
    r.parallel.active=true
    r.parallel.source="A quiet night."
    r.parallel.engine.result=String.chr(27)+"[33m[0m寂静的夜晚。"+String.chr(7)
    assert(r.parallel.action("center"))
    assert(r.parallel.active and r.phone_shared)
    assert(p.state().shared and p.state().source=="A quiet night.")
    assert(p.state().translation=="寂静的夜晚。")
    assert(Phone.Clean.clean_translation("[33m[0m你好。\r\n\r\n第二段。")=="你好。\n\n第二段。")
    print("PASS terminal control cleanup before phone transmission")
    p.set_process(true)
    var url:="/pair/"+p.key+"/state"
    var received:=await request_json(p,url)
    assert(received.shared and received.source=="A quiet night." and received.translation=="寂静的夜晚。")
    await request_json(p,"/pair/"+ "0".repeat(32)+"/state",403)
    await request_json(p,"/state",403)
    print("PASS real HTTP authenticated bilingual data and rejected invalid tokens")
    var base:="/pair/"+p.key
    var html:=await request_html(p,base+"/state-html?n=1")
    assert(html.contains("id='night-state'") and html.contains("寂静的夜晚。"))
    var plain:=await request_html(p,base+"/plain/zh")
    assert(plain.contains("寂静的夜晚。") and not plain.contains("<article>A quiet night."))
    r.parallel.source="<script>alert(1)</script>"
    plain=await request_html(p,base+"/plain/en")
    assert(plain.contains("&lt;script&gt;") and not plain.contains("<script>alert(1)</script>"))
    await request_html(p,"/pair/"+"0".repeat(32)+"/plain/both",403)
    r.parallel.source="A quiet night."
    var frame:=await request_html(p,base+"/state-frame?n=7")
    assert(frame.contains("parent.postMessage(") and frame.contains("寂静的夜晚。") and frame.contains('"sequence":7'))
    r.parallel.source="</script><script>alert(1)</script>"
    frame=await request_html(p,base+"/state-frame?n=8")
    assert(not frame.contains("<script>alert(1)</script>"))
    r.parallel.source="A quiet night."
    await request_html(p,"/pair/"+"0".repeat(32)+"/state-frame?n=9",403)
    print("PASS HTML transport and safe server-rendered reader")
    print("PASS authenticated sequence-tagged refresh frames")
    p.set_process(false)
    r.parallel.source="The rain fell."
    r.parallel.engine.result=""
    assert(p.state().source=="The rain fell." and p.state().translating)
    r.parallel.engine.result="雨落了下来。"
    assert(p.state().translation=="雨落了下来。")
    assert(r.parallel.action("share_phone"))
    assert(r.parallel.active and not r.phone_shared and not p.state().shared)
    p.set_process(true)
    var stopped:=await request_json(p,url)
    assert(not stopped.shared and not stopped.has("translation"))
    var stopped_frame:=await request_html(p,base+"/state-frame?n=10")
    assert(not stopped_frame.contains("雨落了下来。") and stopped_frame.contains('"shared":false'))
    var stopped_html:=await request_html(p,base+"/plain/both")
    assert(not stopped_html.contains("A quiet night.") and not stopped_html.contains("雨落了下来。"))
    p.set_process(false)
    assert(r.parallel.action("center"))
    r.parallel.active=false
    assert(p.state().shared and p.state().source=="")
    r.book.id="different"
    assert(not p.state().shared and not r.phone_shared)
    p.shutdown()
    r.book={}
    host.free()
    print("PASS phone sharing during parallel reading, passage updates and revocation")
    quit()
