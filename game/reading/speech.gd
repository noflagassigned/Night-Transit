extends RefCounted
## One persistent local model. A private, single-slot mailbox keeps book text
## out of arguments and logs. Results are moved into bounded in-memory audio.
var pid:=-1
var folder:=""
var deadline:=0
var error:=""
var audio:AudioStreamWAV
var pending:=false

static func root() -> String:
    if OS.has_feature("editor") and OS.get_environment("NIGHT_NARRATOR")!="":
        return OS.get_environment("NIGHT_NARRATOR")
    return OS.get_executable_path().get_base_dir().path_join("Narrator")

static func installed() -> bool:
    return FileAccess.file_exists(root().path_join("ready.txt"))

func close() -> void:
    if pid>0 and OS.is_process_running(pid):OS.kill(pid)
    pid=-1
    pending=false
    audio=null
    if folder!="":
        for name in ["draft","request","speech.wav","audio.tmp","failed"]:
            if FileAccess.file_exists(folder+name):DirAccess.remove_absolute(folder+name)
        DirAccess.remove_absolute(folder.trim_suffix("/"))
        folder=""

func start(system:bool) -> bool:
    if pid>0 and OS.is_process_running(pid):return true
    close()
    var home:=root()
    if not system and not installed():
        error="Run Set up narration.cmd first."
        return false
    if system and OS.get_name()!="Windows":
        error="Windows voice requires a local Windows installation."
        return false
    folder=ProjectSettings.globalize_path("user://speech-%s/"%Crypto.new().generate_random_bytes(12).hex_encode())
    if DirAccess.make_dir_absolute(folder.trim_suffix("/"))!=OK:
        error="Could not prepare local narration."
        return false
    if system:
        var shell:=OS.get_environment("SystemRoot").path_join("System32/WindowsPowerShell/v1.0/powershell.exe")
        pid=OS.create_process(shell,["-NoProfile","-NonInteractive","-WindowStyle","Hidden","-File",home.path_join("system_voice.ps1"),folder.trim_suffix("/")])
    else:
        var python:=home.get_base_dir().path_join("Translator/pythonw.exe")
        if OS.has_feature("editor") and OS.get_environment("NIGHT_PYTHON")!="":python=OS.get_environment("NIGHT_PYTHON")
        pid=OS.create_process(python,["-I","-B","-S",home.path_join("speak.py"),folder.trim_suffix("/")])
    if pid<=0:error="Narrator unavailable. Check the setup guide."
    return pid>0

func submit(data:Dictionary,system:bool) -> void:
    error=""
    if not start(system):return
    var f:=FileAccess.open(folder+"draft",FileAccess.WRITE)
    if f:
        f.store_string(JSON.stringify(data))
        f.close()
        if DirAccess.rename_absolute(folder+"draft",folder+"request")==OK:
            deadline=Time.get_ticks_msec()+90000
            pending=true
            return
    error="Could not queue narration."

func poll() -> void:
    if not pending:return
    var path:=folder+"speech.wav"
    if FileAccess.file_exists(path):
        audio=AudioStreamWAV.load_from_buffer(FileAccess.get_file_as_bytes(path))
        DirAccess.remove_absolute(path)
        if not audio or audio.get_length()<=0.:error="Empty voice response."
        pending=false
    elif Time.get_ticks_msec()>deadline or FileAccess.file_exists(folder+"failed") or not OS.is_process_running(pid):
        error="Speech unavailable. Check the voice or run setup again."
        pending=false
