extends Node
# The editor and ordinary, single-pack Godot exports have no extra manifest.
# The distribution build embeds exact pack hashes in the core project.
func _ready() -> void:
    var packs:Dictionary=ProjectSettings.get_setting("application/config/resource_packs",{})
    var folder:="/" if OS.has_feature("web") else OS.get_executable_path().get_base_dir()
    for file in packs:
        var path:=folder.path_join(file)
        if (not FileAccess.file_exists(path) or FileAccess.get_sha256(path)!=packs[file]
                or not ProjectSettings.load_resource_pack(path,false)):
            incomplete(file)
            return
    if not packs.is_empty():print("Night Transit mounted ",packs.size()," resource packs")
    set_process_input(false)
    add_child(load("res://night.tscn").instantiate())

func incomplete(file:String) -> void:
    push_error("Missing or damaged "+("music" if file.begins_with("index.music-") else "art")+" pack: "+file)
    if DisplayServer.get_name()=="headless" or OS.get_cmdline_user_args().has("--check"):
        get_tree().quit(2)
        return
    var tip:=Label.new()
    tip.text="Night Transit    /    Incomplete download\n\n"+file+" is missing or damaged.\nExtract the entire game ZIP into a new folder.\n\nPress B or Esc to close."
    tip.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    tip.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
    tip.add_theme_font_size_override("font_size",21)
    tip.add_theme_color_override("font_color",Color("d4ad79"))
    tip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(tip)

func _input(event:InputEvent) -> void:
    if event.is_action_pressed("ui_cancel"):get_tree().quit()
