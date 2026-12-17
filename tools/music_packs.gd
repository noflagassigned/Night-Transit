extends SceneTree
# Run only inside export.py's temporary copy. Keep the original IDs and
# Godot import remaps so the receiver can continue using threaded loads.
const Sound=preload("res://sound.gd")
const SETS=[9,6,9,6,6,6,12,12] # First programme, Overnight additions, Late Set, Moonlight, Still Lit, Crossing, Living Window, Night Weather
# Keep image changes independent of the executable scripts and audio packs.
const ART={
    "cabin":"bloom_map brand card cover exit finish grille guide light_props light_table number pages paper plate poster return_light songbook stamps surface ticket tuner tuner2 tuner3 tuner4 tuner5 underfoot walnut",
    "scenery":"alpine apartments arcades district far_bank firs fronts harbour homes horizon moon_sky outskirts passing pines rooms sills span valley waterfront wave_slopes",
    "weather":"living weather_map"
}
var failure:=""
var exclusions:=PackedStringArray()
var hashes:={}

func pack(name:String,files:Array,extension:String) -> bool:
    var out:=ProjectSettings.globalize_path("res://../"+name)
    var writer:=PCKPacker.new()
    failure=name
    if writer.pck_start(out)!=OK:return false
    for stem in files:
        var relative:="media/%s.%s"%[stem,extension]
        failure=relative
        if exclusions.has(relative):return false
        exclusions.append(relative)
        var remap:="res://"+relative+".import"
        var info:=ConfigFile.new()
        if info.load(remap)!=OK:return false
        var data:String=info.get_value("remap","path","")
        var suffix:=".oggvorbisstr" if extension=="ogg" else ".ctex"
        if not data.begins_with("res://.godot/imported/") or not data.ends_with(suffix):return false
        for file in [remap,data]:
            if writer.add_file(file,ProjectSettings.globalize_path(file))!=OK:return false
    if writer.flush()!=OK:return false
    hashes[name]=FileAccess.get_sha256(out)
    print("Packed ",files.size()," files in ",name," ",hashes[name])
    return hashes[name].length()==64

func _initialize() -> void:
    if not FileAccess.file_exists("res://.distribution-stage"):
        push_error("Run tools/export.sh from the project root.")
        quit(1)
        return
    if not build():
        push_error("Unable to prepare resource packs. "+failure)
        quit(1)
        return
    quit()

func build() -> bool:
    var presets:=ConfigFile.new()
    if presets.load("res://export_presets.cfg")!=OK:return false
    var start:=0
    for count in SETS:
        var name:="index.music-%02d.pck"%(hashes.size()+1)
        if not pack(name,Sound.FILES.slice(start,start+count),"ogg"):return false
        start+=count
    failure="Append new sets to SETS without changing existing track IDs."
    if start!=Sound.FILES.size():return false
    for group in ART:
        if not pack("index.art-%s.pck"%group,Array(ART[group].split(" ")),"png"):return false
    failure="Writing staged settings"
    for section in presets.get_sections():
        if presets.has_section_key(section,"exclude_filter"):
            var old:String=presets.get_value(section,"exclude_filter")
            presets.set_value(section,"exclude_filter",",".join(exclusions)+((","+old) if old else ""))
    ProjectSettings.set_setting("application/config/resource_packs",hashes)
    return presets.save("res://export_presets.cfg")==OK and ProjectSettings.save()==OK
