extends RefCounted
## Filesystem work for the local shelf. Return results to the main thread.
const Epub=preload("res://reading/epub.gd")

static func scan(root:String,cache:Dictionary) -> Dictionary:
    var rows:=[]
    var updated:={}
    var ids:={}
    var folder:=DirAccess.open(root)
    if not folder:return {"error":"Could not open Books. Check the folder permissions."}
    var files:=folder.get_files()
    files.sort()
    for file in files:
        if file.get_extension().to_lower()!="epub" or folder.is_link(file):continue
        var path:=root.path_join(file)
        var stamp:=Vector2i(FileAccess.get_modified_time(path),FileAccess.get_size(path))
        var row:Dictionary=cache.get(path,{})
        if row.get("stamp")!=stamp:
            row=Epub.new().read_book(path,false)
            row.stamp=stamp
        updated[path]=row
        if row.id!="":
            if ids.has(row.id):continue
            ids[row.id]=true
        rows.append(row)
    rows.sort_custom(func(a,b):return a.title.naturalnocasecmp_to(b.title)<0)
    return {"error":"","rows":rows,"cache":updated}

static func load_book(path:String) -> Dictionary:
    if not FileAccess.file_exists(path):return {"error":"This book has moved. Refresh the shelf."}
    return Epub.new().read_book(path,true)

static func import_files(root:String,paths:PackedStringArray,cache:Dictionary) -> Dictionary:
    var known:={}
    for b in cache.values():known[b.id]=true
    var added:=0
    var rejected:=0
    var duplicate:=0
    var last_id:=""
    var folder:=DirAccess.open(root)
    if not folder:return {"error":"Books is unavailable. Check the folder permissions."}
    for path in paths:
        if path.get_extension().to_lower()!="epub" or not FileAccess.file_exists(path):
            rejected+=1
            continue
        var book:=Epub.new().read_book(path,false)
        if book.error!="":
            rejected+=1
            continue
        if known.has(book.id):
            duplicate+=1
            continue
        var dest:=path.get_file()
        if folder.file_exists(dest) or folder.dir_exists(dest):
            dest=dest.get_basename()+"-"+book.id.left(10)+".epub"
        var tmp:=".import-%d-%d.tmp"%[OS.get_process_id(),Time.get_ticks_usec()]
        if folder.file_exists(dest) or folder.dir_exists(dest) or folder.file_exists(tmp) or folder.is_link(dest) or folder.is_link(tmp):
            rejected+=1
            continue
        if folder.copy(path,root.path_join(tmp))!=OK:
            rejected+=1
            continue
        if FileAccess.get_sha256(root.path_join(tmp))!=book.id or folder.file_exists(dest) or folder.rename(tmp,dest)!=OK:
            folder.remove(tmp)
            rejected+=1
            continue
        added+=1
        last_id=book.id
        known[book.id]=true
    var result:=scan(root,cache)
    result.message="%d added    /    %d already here    /    %d skipped"%[added,duplicate,rejected]
    result.focus=last_id
    return result
