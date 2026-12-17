extends Node
## Opt-in, read-only LAN companion. Only the explicitly shared current book page
## and active parallel passage are visible. No library, files or remote actions.
const Clean=preload("res://reading/translation.gd")
const PORT=8737
const LIMIT=4096
const MAX_CLIENTS=8
const PAGE="""<!doctype html><html lang="en"><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="theme-color" content="#080d0f"><title>Night Transit | Shared reading</title>
<style>
*{box-sizing:border-box}body{margin:0;background:#080d0f;color:#d7c6a8;font:18px system-ui,sans-serif}main{max-width:720px;margin:auto;padding:24px 20px 80px}small{color:#92aa9e;letter-spacing:.12em}h1{font:28px Georgia,serif;margin:20px 0 8px;overflow-wrap:anywhere}h2{font:15px system-ui;color:#92aa9e;letter-spacing:.08em;margin:24px 0 10px}p{line-height:1.65;color:#a5b5ab}nav{display:flex;gap:8px;margin:20px 0;flex-wrap:wrap}button{flex:1;background:#142123;color:#dcc6a0;border:1px solid #3b514a;border-radius:8px;padding:12px 8px;font:15px system-ui}button[aria-pressed=true]{border-color:#d7a86a;color:#f1d2a0}article{white-space:pre-wrap;overflow-wrap:anywhere;font:1.05em/1.85 Georgia,serif}article[lang=zh-Hans]{font-family:system-ui,sans-serif}section{margin-bottom:28px}#note{font-size:14px}[hidden]{display:none!important}
</style><main><small>NIGHT TRANSIT / SHARED READING</small><h1 id="title">Waiting for the reader</h1><p id="chapter"></p>
<nav aria-label="Reading language"><button data-view="both" aria-pressed="true">双语 / Both</button><button data-view="en" aria-pressed="false">English</button><button data-view="zh" aria-pressed="false">中文</button></nav>
<nav aria-label="Text size"><button id="smaller">A−</button><button id="larger">A+</button></nav>
<p id="note">Connecting…</p><p><a id="fallback" hidden style="color:#d7a86a">Open simple reader / 简易阅读</a></p><div id="transport" hidden></div><section id="english" hidden><h2 id="enLabel">ENGLISH</h2><article id="original"></article></section>
<section id="chinese" hidden><h2>简体中文</h2><article lang="zh-Hans" id="translation"></article></section>
<section id="pageSection" hidden><h2>FULL CURRENT PAGE / 当前页原文</h2><article id="pageText"></article></section><section id="fullChinese" hidden><h2>FULL PAGE / 整页译文</h2><article lang="zh-Hans" id="fullTranslation"></article></section>
</main><script>
const $=id=>document.getElementById(id);
const parts=location.pathname.split('/');
const token=(parts[1]==='pair'?parts[2]:'')||location.hash.slice(1);
const paired=/^[a-f0-9]{32}$/.test(token);
const endpoint='/pair/'+token+'/state-frame';
if(paired){$('fallback').href='/pair/'+token+'/plain/both';$('fallback').hidden=false;}
let busy=false,view=['en','zh','both'].includes(parts[4])?parts[4]:'both',size=18,last=null,position=null,requestVersion=0,lastGood=0,frame=null;
// Save appearance only. A fresh link may explicitly select a language.
const prefKey='night-reading-appearance-v1';
try{
  const p=JSON.parse(localStorage.getItem(prefKey)||'{}');
  if(!parts[4]&&['both','zh','en'].includes(p.view))view=p.view;
  if(Number.isInteger(p.size)&&p.size>=14&&p.size<=32)size=p.size;
}catch{}
function appearance(save){
  document.body.style.fontSize=size+'px';
  if(paired)$('fallback').href='/pair/'+token+'/plain/'+view;
  if(save)try{localStorage.setItem(prefKey,JSON.stringify({view,size}));}catch{}
}
appearance(false);
function show(s){
  const active=s.shared===true;
  $('title').textContent=active?s.title:'Waiting for the reader';
  $('chapter').textContent=active?s.chapter:'';
  $('original').textContent=active?(s.source||s.page):'';
  const pageChinese=s.page_translation||'';
  const pageStatus=s.page_error?('整页翻译暂不可用 / '+(s.page_detail||'Turn the page or restart sharing.')):s.page_pending?(s.page_try_fallback?'正在使用备用翻译 / Trying Argos…':s.page_attempt?'正在重试 / Retrying… ('+s.page_attempt+')':'正在翻译整页…'):'';
  $('translation').textContent=active?(s.source?(s.translation||(s.translating?'正在翻译…':'暂时无法翻译。')):[pageChinese,pageStatus].filter(Boolean).join('\\n\\n')):'';
  $('fullTranslation').textContent=active?[pageChinese,pageStatus].filter(Boolean).join('\\n\\n'):'';
  $('pageText').textContent=active?s.page:'';
  $('enLabel').textContent=s.source?'SELECTED ENGLISH / 所选原文':'ENGLISH / 原文';
  $('english').hidden=!active||view==='zh';
  $('chinese').hidden=!active||view==='en';
  $('pageSection').hidden=!active||view==='zh'||!s.source||s.source===s.page||!s.page;
  $('fullChinese').hidden=!active||view==='en'||!s.source;
  $('note').textContent=active?('跟随主设备 / Following the host'+(s.page_fallback?' · Argos fallback':'')):(s.note||'Waiting for the host to share a page.');
  if(active&&position!==s.position){position=s.position;window.scrollTo(0,0);}
  if(!active)position=null;
}
document.querySelectorAll('[data-view]').forEach(b=>b.setAttribute('aria-pressed',String(b.dataset.view===view)));
document.querySelectorAll('[data-view]').forEach(b=>b.onclick=()=>{
  view=b.dataset.view;appearance(true);
  document.querySelectorAll('[data-view]').forEach(x=>x.setAttribute('aria-pressed',String(x===b)));
  if(last)show(last);
});
$('smaller').onclick=()=>{size=Math.max(14,size-2);appearance(true)};
$('larger').onclick=()=>{size=Math.min(32,size+2);appearance(true)};
function blank(note){last=null;show({shared:false,note})}
function failure(note){if(last&&last.shared&&Date.now()-lastGood<6000){$('note').textContent='Reconnecting… (previous page)';}else{blank(note);}}
let timeoutId=0;
function cleanup(){
  clearTimeout(timeoutId);
  if(frame){frame.remove();frame=null;}
  busy=false;
}
function refresh(){
  if(document.hidden)return;
  if(last&&last.shared&&Date.now()-lastGood>=6000)blank('Host response delayed. Reconnecting…');
  if(busy)return;
  if(!paired){blank('No pairing code. Scan the current QR code.');return;}
  busy=true;const version=++requestVersion;
  frame=document.createElement('iframe');
  frame.title='Local reading update';frame.hidden=true;
  frame.src=endpoint+'?n='+version;
  timeoutId=setTimeout(()=>{
    if(version!==requestVersion)return;
    cleanup();failure('Host response timed out. Keep the Deck awake.');
  },4500);
  $('transport').appendChild(frame);
}
window.addEventListener('message',event=>{
  if(!frame||event.origin!==location.origin||event.source!==frame.contentWindow||document.hidden)return;
  const message=event.data;
  if(!message||message.kind!=='night-reading'||message.sequence!==requestVersion||!message.state||typeof message.state.shared!=='boolean')return;
  cleanup();lastGood=Date.now();
  // Preserve scroll and text selection during unchanged one-second refreshes.
  if(JSON.stringify(message.state)===JSON.stringify(last)&&!$('note').textContent.startsWith('Reconnecting'))return;
  last=message.state;show(last);
});
document.addEventListener('visibilitychange',()=>{
  if(document.hidden){requestVersion++;cleanup();blank('Paused');}
  else refresh();
});
window.addEventListener('pagehide',()=>{requestVersion++;cleanup();blank('Paused');});
window.addEventListener('pageshow',()=>refresh());
refresh();setInterval(refresh,1000);
</script></html>"""
var server:=TCPServer.new()
var clients:Array[Dictionary]=[]
var key:=""
var host:=""
var shared_book:=""
var pages:=preload("res://reading/page_translation.gd").new()
var page_id:=""
var next_page_check:=0
var game:Node

static func private_ipv4(ip:String) -> bool:
    var p:=ip.split(".")
    if p.size()!=4:return false
    for v in p:
        if not v.is_valid_int() or int(v)<0 or int(v)>255 or str(int(v))!=v:return false
    return p[0]=="10" or (p[0]=="192" and p[1]=="168") or (p[0]=="172" and int(p[1])>=16 and int(p[1])<=31)

func start(owner_game:Node) -> void:
    game=owner_game
    var ip:=OS.get_environment("NIGHT_PHONE_BIND")
    key=OS.get_environment("NIGHT_PHONE_TOKEN")
    set_process(false)
    if ip=="" or not private_ipv4(ip) or not IP.get_local_addresses().has(ip):return
    if key.length()!=32 or not key.is_valid_hex_number(false) or key!=key.to_lower():return
    host=ip+":"+str(PORT)
    if server.listen(PORT,ip)!=OK:
        push_warning("Phone pairing could not listen on the selected LAN address.")
        return
    set_process(true)
    print("Local phone pairing enabled on "+host)

func _exit_tree() -> void:
    shutdown()

func shutdown() -> void:
    set_process(false)
    for client in clients:client.peer.disconnect_from_host()
    clients.clear()
    if is_instance_valid(game) and is_instance_valid(game.reader):game.reader.phone_shared=false
    shared_book=""
    pages.stop()
    server.stop()

func toggle_sharing() -> String:
    if not server.is_listening():return "Start the phone pairing launcher first."
    if shared_book!="":
        shared_book=""
        game.reader.phone_shared=false
        pages.stop()
        return "Phone reading stopped."
    var r=game.reader
    if not r.visible or r.mode!="page" or r.book.is_empty():
        return "Open a book before sharing."
    shared_book=str(r.book.id)
    r.phone_shared=true
    next_page_check=0
    return "Phone sharing on"

static func page_text(r,number:int=-1) -> String:
    if number<0:number=r.page
    if number<0 or number>=r.layout.pages.size():return ""
    var output:=""
    var previous_block:=-1
    for line in r.layout.pages[number]:
        var block:Dictionary=line.block
        var span:Vector2i=line.p.get_line_range(line.n)
        if previous_block!=int(block.start) and not output.is_empty():output+="\n\n"
        output+=str(block.text).substr(span.x,span.y-span.x)
        previous_block=int(block.start)
    return output.left(12000)

func state() -> Dictionary:
    var r=game.reader
    if shared_book!="" and (not r.phone_shared or r.book.is_empty() or str(r.book.id)!=shared_book):
        shared_book=""
        r.phone_shared=false
    if shared_book=="":
        return {"shared":false,"note":"Connected. Open a book and turn on Share phone (R3 in Parallel Reading)."}
    if not r.visible or r.mode!="page" or game.asleep or game.leaving or game.benchmark.active:
        return {"shared":false,"note":"Connected. Reading is paused; return to the book on the host."}
    if r.chapter<0 or r.chapter>=r.book.sections.size():return {"shared":false}
    var current_text:=page_text(r)
    var p=r.parallel
    var current_id:String=pages.page_key(shared_book,r.chapter,current_text,p.engine.preferred)
    var page:Dictionary=pages.view(current_id)
    var source:String=p.source.left(6000) if p.active else ""
    var translation:String=Clean.clean_translation(p.engine.result).left(24000) if p.active else ""
    var error:bool=p.active and p.engine.error!=""
    return {"shared":true,"title":Clean.clean_controls(str(r.book.title)).left(400),
        "chapter":Clean.clean_controls(str(r.book.sections[r.chapter].title)).left(400),
        "page":Clean.clean_controls(current_text),"source":Clean.clean_controls(source),"translation":translation,
        "translating":p.active and translation=="" and not error,"error":error,
        "page_translation":Clean.clean_translation(str(page.get("text",""))),"page_pending":not page.get("done",false),
        "page_error":page.get("error",false),
        "page_detail":str(page.get("detail","")).left(160),"page_attempt":int(page.get("attempt",0)),"page_engine":str(page.get("engine","")),"page_fallback":page.get("used_argos",false),"page_try_fallback":page.get("try_argos",false),
        "position":current_id+":"+str(p.anchor if p.active else -1)+":"+source.sha256_text()}

func simple_reader(mode:String,embedded:bool=false) -> String:
    var s:=state()
    var base:="/pair/"+key+"/plain/"
    var out:="<!doctype html><html lang='en'><head><meta charset='utf-8'><meta name='viewport' content='width=device-width,initial-scale=1'><meta name='theme-color' content='#080d0f'>"
    if not embedded:out+="<meta name='description' content='Manual refresh fallback'>"
    out+="<title>Night Transit | Simple reader</title><style>html{background:#080d0f;color:#e3d3b4}body{max-width:720px;margin:auto;padding:24px;font:20px/1.8 system-ui,sans-serif}article{white-space:pre-wrap;overflow-wrap:anywhere}a{color:#d7a86a;margin-right:16px}h2,small{color:#94b4a6}h2{font-size:17px}</style></head><body>"
    if embedded:
        # Text node rather than inline script; escape all book content.
        return out+"<pre id='night-state'>"+JSON.stringify(s).xml_escape()+"</pre></body></html>"
    out+="<small>NIGHT TRANSIT / SIMPLE READER</small><nav><a href='"+base+"both'>双语 / Both</a><a href='"+base+"en'>English</a><a href='"+base+"zh'>中文</a></nav>"
    if not s.shared:
        out+="<h1>Connected</h1><p>"+str(s.get("note","Waiting for the host.")).xml_escape()+"</p>"
    else:
        out+="<h1>"+str(s.title).xml_escape()+"</h1><small>"+str(s.chapter).xml_escape()+"</small>"
        var en:String=str(s.source) if s.source!="" else str(s.page)
        var zh:String=str(s.translation) if s.source!="" else str(s.page_translation)
        if zh=="":zh="正在翻译…" if s.translating or s.page_pending else "译文暂不可用。"
        if s.source=="" and s.page_error:zh+="\n"+str(s.page_detail)
        if s.source=="" and s.page_fallback:out+="<p><small>部分译文由备用引擎生成 / Argos fallback used.</small></p>"
        if mode!="zh":out+="<h2>ENGLISH</h2><article>"+en.xml_escape()+"</article>"
        if mode!="en":out+="<h2>简体中文</h2><article>"+zh.xml_escape()+"</article>"
    return out+"<p><a href='"+base+mode+"'>刷新 / Refresh page</a></p></body></html>"

func frame_payload(sequence:int) -> String:
    var data:=JSON.stringify({"kind":"night-reading","sequence":sequence,"state":state()})
    # Prevent book text from ending the script tag, including obscure JS line breaks.
    data=data.replace("<","\\u003c").replace(">", "\\u003e").replace("&","\\u0026").replace(String.chr(0x2028),"\\u2028").replace(String.chr(0x2029),"\\u2029")
    return "<!doctype html><meta charset='utf-8'><script>parent.postMessage("+data+",location.origin);</script>"

func reply(code:String,kind:String,body:String,embedded:bool=false) -> PackedByteArray:
    var bytes:=body.to_utf8_buffer()
    var headers:="HTTP/1.1 "+code+"\r\nContent-Type: "+kind+"\r\nContent-Length: "+str(bytes.size())+"\r\nConnection: close\r\nCache-Control: no-store\r\nX-Content-Type-Options: nosniff\r\nReferrer-Policy: no-referrer\r\nX-Frame-Options: DENY\r\nContent-Security-Policy: default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; connect-src 'self'; base-uri 'none'; frame-ancestors 'none'\r\n\r\n"
    headers=headers.replace("connect-src 'self';","connect-src 'self'; frame-src 'self';")
    if embedded:
        headers=headers.replace("X-Frame-Options: DENY","X-Frame-Options: SAMEORIGIN").replace("frame-ancestors 'none'","frame-ancestors 'self'")
    var result:=headers.to_utf8_buffer()
    result.append_array(bytes)
    return result

func reject(code:String) -> PackedByteArray:
    return reply(code,"text/plain; charset=utf-8","Unavailable")

func handle(raw:String) -> PackedByteArray:
    var lines:=raw.split("\r\n")
    var request:=lines[0].split(" ",false)
    if request.size()!=3 or request[2]!="HTTP/1.1":return reject("400 Bad Request")
    var headers:={}
    for i in range(1,lines.size()):
        if lines[i]=="":break
        var colon:=lines[i].find(":")
        if colon<=0:return reject("400 Bad Request")
        var name:=lines[i].left(colon).to_lower()
        if headers.has(name):
            if name in ["host","origin","x-night-key","content-length","transfer-encoding"]:return reject("400 Bad Request")
            continue
        headers[name]=lines[i].substr(colon+1).strip_edges()
    if headers.get("host","")!=host:return reject("403 Forbidden")
    if headers.has("transfer-encoding") or headers.get("content-length","0")!="0":return reject("400 Bad Request")
    if headers.has("origin") and headers.origin!="http://"+host:return reject("403 Forbidden")
    if request[0]!="GET":return reject("405 Method Not Allowed")
    var route:String=request[1].get_slice("?",0)
    if route=="/":return reply("200 OK","text/html; charset=utf-8",PAGE)
    var paired:="/pair/"+key
    if key.length()==32 and (route==paired or route==paired+"/"):
        return reply("200 OK","text/html; charset=utf-8",PAGE)
    if key.length()==32 and (route==paired+"/state" or (route=="/state" and headers.get("x-night-key","")==key)):
        return reply("200 OK","application/json; charset=utf-8",JSON.stringify(state()))
    if key.length()==32 and route==paired+"/state-html":
        return reply("200 OK","text/html; charset=utf-8",simple_reader("both",true),true)
    if key.length()==32 and route==paired+"/state-frame":
        var query:String=request[1].get_slice("?",1)
        var seq:String=query.trim_prefix("n=")
        if not query.begins_with("n=") or not seq.is_valid_int() or seq.length()>10:return reject("400 Bad Request")
        return reply("200 OK","text/html; charset=utf-8",frame_payload(int(seq)),true)
    if key.length()==32 and route in [paired+"/read/both",paired+"/read/en",paired+"/read/zh"]:
        return reply("200 OK","text/html; charset=utf-8",PAGE)
    if key.length()==32 and route in [paired+"/plain/both",paired+"/plain/en",paired+"/plain/zh"]:
        return reply("200 OK","text/html; charset=utf-8",simple_reader(route.get_file()))
    if route.begins_with("/pair/") or route=="/state":return reject("403 Forbidden")
    return reject("404 Not Found")

func _process(_delta:float) -> void:
    if game.leaving:
        shutdown()
        return
    var r=game.reader
    if shared_book!="" and (not r.phone_shared or r.book.is_empty() or str(r.book.id)!=shared_book):
        shared_book=""
        r.phone_shared=false
    if shared_book=="" or not r.visible or r.mode!="page" or game.asleep or game.benchmark.active:
        pages.stop()
        page_id=""
    elif Time.get_ticks_msec()>=next_page_check:
        next_page_check=Time.get_ticks_msec()+250
        var current:=page_text(r)
        var following:=""
        if r.page+1<r.layout.pages.size():following=page_text(r,r.page+1)
        var engine:String=r.parallel.engine.preferred
        page_id=pages.page_key(shared_book,r.chapter,current,engine)
        var next_id:String=pages.page_key(shared_book,r.chapter,following,engine) if following!="" else ""
        pages.tick(r,page_id,next_id,current,following)
    var now:=Time.get_ticks_msec()
    if clients.size()<MAX_CLIENTS and server.is_connection_available():
        var peer:=server.take_connection()
        if peer:clients.append({"peer":peer,"input":"","output":PackedByteArray(),"sent":0,"drain":0,"deadline":now+7000})
    for i in range(clients.size()-1,-1,-1):
        var c:=clients[i]
        var peer:StreamPeerTCP=c.peer
        peer.poll()
        var close:=peer.get_status()!=StreamPeerTCP.STATUS_CONNECTED or now>int(c.deadline)
        if not close and c.output.is_empty():
            var count:=peer.get_available_bytes()
            if count>LIMIT-c.input.length():
                close=true
            elif count>0:
                c.input+=peer.get_utf8_string(count)
                var end:int=c.input.find("\r\n\r\n")
                if end>=0:
                    c.output=handle(c.input.left(end+4)) if end+4==c.input.length() else reject("400 Bad Request")
        if not close and not c.output.is_empty():
            if c.sent>=c.output.size():
                close=now>=int(c.drain)
            else:
                var sent:Array=peer.put_partial_data(c.output.slice(c.sent))
                if sent[0]!=OK:close=true
                else:
                    c.sent+=int(sent[1])
                    if c.sent>=c.output.size():c.drain=now+250
        if close:
            peer.disconnect_from_host()
            clients.remove_at(i)
