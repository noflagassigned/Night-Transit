extends RefCounted
## Fixed-size directory, small independent DEFLATE blocks. No network or import database.
# WordNet primarily covers content words. Include common grammatical uses.
const BASIC={
    "the":"article   ·   Identifies a particular person or thing known to the reader.",
    "a":"article   ·   One unspecified person or thing.",
    "an":"article   ·   A single unspecified thing, used before a vowel sound.",
    "and":"conjunction   ·   Connects words or groups of words.",
    "but":"conjunction   ·   Introduces a contrast or exception.",
    "or":"conjunction   ·   Introduces another possibility.",
    "of":"preposition   ·   Connects something with its owner, origin or contents.",
    "to":"preposition   ·   Towards a destination. Also introduces an infinitive.",
    "in":"preposition   ·   Inside a place or during a period of time.",
    "at":"preposition   ·   Marks a place, time or target.",
    "from":"preposition   ·   Identifies an origin or starting point.",
    "with":"preposition   ·   In the company of, using or having something.",
    "for":"preposition   ·   Marks a purpose, recipient or duration.",
    "on":"preposition   ·   Resting against a surface or occurring on a certain day.",
    "by":"preposition   ·   Near, through the action of, or no later than.",
    "as":"conjunction   ·   While, because, or in the same way.",
    "if":"conjunction   ·   Introduces a condition or uncertainty.",
    "i":"pronoun   ·   The speaker, as the subject of a verb.",
    "me":"pronoun   ·   The speaker, as the object of a verb or preposition.",
    "you":"pronoun   ·   The person or people being addressed.",
    "he":"pronoun   ·   Refers to a male person already identified.",
    "she":"pronoun   ·   Refers to a female person already identified.",
    "it":"pronoun   ·   Refers to a thing, situation or idea.",
    "we":"pronoun   ·   The speaker together with at least one other person.",
    "they":"pronoun   ·   People or things mentioned earlier, or a person of unspecified gender.",
    "that":"determiner   ·   Identifies a more distant or previously mentioned thing.",
    "this":"determiner   ·   Identifies something nearby or under discussion.",
    "her":"pronoun   ·   The object form of she. Also indicates something belonging to her.",
    "his":"determiner   ·   Belonging to him.",
    "their":"determiner   ·   Belonging to them.",
    "my":"determiner   ·   Belonging to the speaker."
}
const LABELS=["Automatic","English","Español","中文 → English","Off"]
const FILES=["","en","es","zh"]
var language:=0
var file:FileAccess
var cache:={}
static var han:FontFile

static func folder() -> String:
    var override:=OS.get_environment("NIGHT_DICTIONARIES")
    if override!="":return override
    var base:=ProjectSettings.globalize_path("res://").trim_suffix("/").get_base_dir() if OS.has_feature("editor") else OS.get_executable_path().get_base_dir()
    return base.path_join("Dictionaries")

static func font(primary:Font) -> Font:
    if not han:
        var path:=folder().path_join("NotoSansSC-Regular.otf")
        if not FileAccess.file_exists(path):return primary
        han=FontFile.new()
        if han.load_dynamic_font(path)!=OK:
            han=null
            return primary
    var face:=FontVariation.new()
    face.base_font=primary
    face.fallbacks=[han]
    return face

static func chinese(ch:String) -> bool:
    if ch.is_empty():return false
    var n:=ch.unicode_at(0)
    return (n>=0x3400 and n<=0x9fff) or (n>=0xf900 and n<=0xfaff) or n>=0x20000

func use(lang:int) -> void:
    if lang==language:return
    cache.clear()
    language=lang
    file=null
    if lang<1 or lang>3:return
    file=FileAccess.open(folder().path_join(FILES[lang]+".ntd"),FileAccess.READ)
    if file and (file.get_length()<98308 or file.get_buffer(4).get_string_from_ascii()!="NTD1"):file=null

func entry(word:String) -> Array:
    if not file or word.length()>128:return []
    var h:=0
    for i in word.length():h=(h*31+word.unicode_at(i))%8192
    if not cache.has(h):
        file.seek(4+12*h)
        var start:=file.get_32()
        var length:=file.get_32()
        var size:=file.get_32()
        if size>1048576 or length>1048576 or start+length>file.get_length():return []
        file.seek(start)
        var buf:=file.get_buffer(length).decompress(size,FileAccess.COMPRESSION_DEFLATE)
        if buf.size()!=size:return []
        var data=JSON.parse_string(buf.get_string_from_utf8())
        if not data is Dictionary:return []
        if cache.size()>=32:cache.erase(cache.keys()[0])
        cache[h]=data
    var result=cache[h].get(word,[])
    return result if result is Array and result.size()==2 and result[0] is Array and result[1] is Array else []

func english_forms(word:String) -> Array:
    var forms:=[]
    for pair in [["ies","y"],["ied","y"],["ing",""],["ing","e"],["ed",""],["ed","e"],["es",""],["s",""],["er",""],["est",""]]:
        if word.ends_with(pair[0]):
            var stem:=word.trim_suffix(pair[0])
            forms.append(stem+pair[1])
            if stem.length()>2 and stem[-1]==stem[-2]:forms.append(stem.left(-1))
    return forms

func meaning(original:String) -> String:
    if not file:return "Dictionary unavailable. Check the Dictionaries folder beside the game."
    var word:=original.to_lower().replace("’","'").trim_suffix("'s")
    var data:=entry(word)
    var lines:Array=[]
    var forms:Array=[]
    if data:
        lines=data[0].duplicate()
        forms=data[1]
    if language==1 and lines.is_empty() and forms.is_empty():forms=english_forms(word)
    for base in forms:
        var match_data:=entry(base)
        if match_data:
            lines.append("→  "+base)
            lines.append_array(match_data[0])
            break
    if language==3 and word.length()>1:
        for ch in word:
            var single:=entry(ch)
            if single and single[0]:lines.append(ch+"    "+single[0][0])
    if language==1 and BASIC.has(word):lines.push_front(BASIC[word])
    if lines.is_empty():
        return "Sin entrada. Prueba otra forma de la palabra." if language==2 else "No entry found. Try another form or check the book’s dictionary."
    return "\n".join(lines)
