extends RefCounted
## One short-lived CPU worker at a time. No shell or text in arguments.
const VERSION="argos-en-zh-1.9-nt1"
const MAX_TEXT=6000
const HY_VERSION="hymt3-1.8b-q4km-bae6e591-p2"
const HY_DIGEST="bae6e591103654ff43ef0de7d1492f6e6df1f955505f6bb2cc52e86fc399a942"
var preferred:=""
var engine_name:="Argos"
var advanced:=false
var pid:=-1
var job:=""
var deadline:=0
var cache:=""
var result:=""
var error:=""
var key:=""
var cached:=false

static func clean_controls(value:String) -> String:
    # Keep readable line breaks, tabs and Unicode, but never terminal controls.
    var osc:=RegEx.create_from_string("\\x1b\\][^\\x07\\x1b]*(?:\\x07|\\x1b\\\\)")
    value=osc.sub(value,"",true)
    var csi:=RegEx.create_from_string("(?:\\x1b\\[|\\x9b)[0-?]*[ -/]*[@-~]")
    value=csi.sub(value,"",true)
    value=value.replace("\r\n","\n").replace("\r","\n")
    var controls:=RegEx.create_from_string("[\\x00-\\x08\\x0b\\x0c\\x0e-\\x1f\\x7f-\\x9f]")
    return controls.sub(value,"",true)

static func clean_translation(value:String) -> String:
    var bare:=RegEx.create_from_string("\\[(?:[0-9]{1,3};)*[0-9]{0,3}m")
    return bare.sub(clean_controls(value),"",true).strip_edges()

func clear_job() -> void:
    # The Hy worker watches its request file and terminates its own child.
    if pid>0 and OS.is_process_running(pid) and not advanced:OS.kill(pid)
    pid=-1
    if job!="":
        for suffix in [".req",".reply",".partial",".tmp"]:
            if FileAccess.file_exists(job+suffix):DirAccess.remove_absolute(job+suffix)
    job=""

func request(state:String,book:String,chapter:int,source:String) -> void:
    clear_job()
    result=""
    error=""
    cached=false
    var root:=OS.get_executable_path().get_base_dir().path_join("Translator")
    if OS.has_feature("editor") and OS.get_environment("NIGHT_TRANSLATOR")!="":
        root=OS.get_environment("NIGHT_TRANSLATOR")
    var runtime:=root.path_join("llama").path_join("llama-completion.exe" if OS.get_name()=="Windows" else "llama-completion")
    var ready:=FileAccess.get_file_as_string(root.path_join("hymt3.ready")).strip_edges()==HY_DIGEST and FileAccess.file_exists(runtime) and FileAccess.file_exists(root.path_join("Hy-MT3-1.8B-Q4_K_M.gguf")) and FileAccess.file_exists(root.path_join("hymt3.py"))
    advanced=preferred=="Hy-MT3" or (preferred=="" and ready)
    engine_name="Hy-MT3" if advanced else "Argos"
    key=JSON.stringify([HY_VERSION if advanced else VERSION,book,chapter,source]).sha256_text()
    if advanced and source.length()>1800:
        error="Hy-MT3: choose a shorter passage (up to 1800 characters)."
        return
    if source.length()>MAX_TEXT or source.strip_edges().is_empty():
        error="Choose a shorter passage on the page."
        return
    cache=ProjectSettings.globalize_path(state+".translations")
    if DirAccess.make_dir_recursive_absolute(cache)!=OK:
        error="Could not open local translation storage."
        return
    var hit:=cache.path_join(key+".txt")
    if FileAccess.file_exists(hit):
        var old:=FileAccess.get_file_as_string(hit)
        result=clean_translation(old)
        cached=not result.is_empty()
        if cached:
            if result!=old:write(hit,result)
            return
    var python:=root.path_join("pythonw.exe") if OS.get_name()=="Windows" else "/usr/bin/python3"
    if OS.has_feature("editor") and OS.get_environment("NIGHT_PYTHON")!="":
        python=OS.get_environment("NIGHT_PYTHON")
    if advanced:
        if not ready or not FileAccess.file_exists(python):
            error="Hy-MT3 not installed. See Translator/Sources.md or switch to Argos."
            return
    elif not FileAccess.file_exists(python) or not FileAccess.file_exists(root.path_join("translate.py")) or not FileAccess.file_exists(root.path_join("model/model.bin")) or (OS.get_name()=="Windows" and not FileAccess.file_exists(root.path_join("ready.txt"))):
        error="Run Set up translation.cmd on Windows, or install Hy-MT3."
        return
    job=cache.path_join("job-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()])
    if not write(job+".req",source):
        error="Could not prepare the local passage."
        clear_job()
        return
    pid=OS.create_process(python,["-B","-S",root.path_join("hymt3.py" if advanced else "translate.py"),job+".req"])
    deadline=Time.get_ticks_msec()+(175000 if advanced else 60000)
    if pid<=0:
        error="Could not start the translator. Run setup again."
        clear_job()

func write(path:String,value:String) -> bool:
    var f:=FileAccess.open(path,FileAccess.WRITE)
    if not f:return false
    f.store_string(value)
    f.flush()
    var ok:=f.get_error()==OK
    f.close()
    return ok

func poll() -> bool:
    if pid<=0:return false
    if FileAccess.file_exists(job+".reply"):
        var reply=JSON.parse_string(FileAccess.get_file_as_string(job+".reply"))
        if reply is Dictionary:
            if reply.get("translation") is String:
                result=clean_translation(reply.translation)
            elif reply.get("error") is String:
                match reply.error:
                    "TimeoutError":error="Translation timed out."
                    "RuntimeError":error="Translation engine exited unsuccessfully."
                    "EmptyOutputError":error="Hy-MT3 returned no text."
                    "NonChineseOutputError":error="Hy-MT3 returned no Chinese characters."
                    "PromptEchoError":error="Hy-MT3 repeated its instruction."
                    "ValueError":error="Translation engine returned invalid text."
                    "FileNotFoundError":error="Translation model or runtime missing."
                    "UnicodeDecodeError":error="Translation engine returned invalid UTF-8."
                    _:error="Translation worker failed: "+str(reply.error).left(60)
    elif OS.is_process_running(pid):
        if Time.get_ticks_msec()<deadline:return false
        error="Translation timed out. Try a shorter passage."
    if result=="" and error=="":error="Translation unavailable. Check setup and try a shorter selection."
    if result!="" and write(job+".tmp",result):
        DirAccess.rename_absolute(job+".tmp",cache.path_join(key+".txt"))
    clear_job()
    return true
