extends RefCounted
## Current page first, one next page second. Retry failures without poisoning the cache.
const Worker=preload("res://reading/translation.gd")
const CHUNK=700
const MIN_CHUNK=160
const MAX_RETRIES=2
const RETRY_MS=1000
var worker=Worker.new()
var entries:Dictionary={}
var running:=""
var index:=0
var cooldown:=0

static func split_text(text:String,maximum:int=CHUNK) -> Array[String]:
    var result:Array[String]=[]
    var pos:=0
    while pos<text.length():
        var count:=mini(maximum,text.length()-pos)
        if count<text.length()-pos:
            var cut:=text.substr(pos,count)
            var boundary:=maxi(cut.rfind("\n"),maxi(cut.rfind(". "),cut.rfind(" ")))
            if boundary>=count/2:count=boundary+1
        var part:=text.substr(pos,count).strip_edges()
        if not part.is_empty():result.append(part)
        pos+=count
    return result

static func page_key(book:String,chapter:int,text:String,engine:String) -> String:
    return JSON.stringify([book,chapter,text,engine]).sha256_text()

func stop(clear:bool=true) -> void:
    if not running.is_empty():worker.clear_job()
    running=""
    index=0
    if clear:entries.clear()

func view(id:String) -> Dictionary:
    return entries.get(id,{})

func prepare(id:String,source:String) -> void:
    if not entries.has(id):
        entries[id]={"chunks":split_text(source),"parts":[],"done":false,"error":false,"text":"","attempt":0,"retry_at":0,"detail":"","engine":"","try_argos":false,"used_argos":false,"used_hy":false}
        if entries[id].chunks.is_empty():entries[id].done=true

func finish_job(now:int) -> void:
    var item:Dictionary=entries[running]
    if worker.result.is_empty():
        item.detail=worker.error if worker.error!="" else "No translation returned."
        item.attempt+=1
        var chunk:String=item.chunks[index]
        # Split slow/invalid generations rather than repeating a large request forever.
        if item.attempt==1 and chunk.length()>MIN_CHUNK*2:
            var smaller:=split_text(chunk,ceili(chunk.length()/2.0))
            if smaller.size()>1:
                item.chunks.remove_at(index)
                for j in range(smaller.size()-1,-1,-1):item.chunks.insert(index,smaller[j])
        # The final attempt uses the bundled lightweight engine instead of
        # repeating the same failed Hy-MT3 generation.
        if worker.engine_name=="Hy-MT3" and item.attempt>=MAX_RETRIES:
            item.try_argos=true
        if item.attempt>MAX_RETRIES:
            item.error=true
            item.done=true
        else:
            item.retry_at=now+RETRY_MS*item.attempt
    else:
        if worker.engine_name=="Argos" and item.try_argos:item.used_argos=true
        if worker.engine_name=="Hy-MT3":item.used_hy=true
        item.try_argos=false
        item.parts.append(worker.result)
        item.text="\n\n".join(PackedStringArray(item.parts))
        item.attempt=0
        item.retry_at=0
        item.detail=""
        item.done=item.parts.size()>=item.chunks.size()
    running=""

func tick(r,current:String,next:String,current_text:String,next_text:String,now:int=-1) -> void:
    if now<0:now=Time.get_ticks_msec()
    if r.parallel.active and r.parallel.engine.pid>0:
        if not running.is_empty():
            stop(false)
            cooldown=now+700
        return
    if now<cooldown:return
    if not running.is_empty() and running!=current and running!=next:
        stop(false)
        cooldown=now+700
        return
    # Failed prefetch gets a fresh bounded retry budget when promoted to current.
    prepare(current,current_text)
    var active:Dictionary=entries[current]
    if active.get("prefetched",false):
        active.prefetched=false
        if active.error:
            active.error=false
            active.done=false
            active.attempt=0
            active.retry_at=0
            active.try_argos=false
    if next!="":
        prepare(next,next_text)
        entries[next].prefetched=true
    for id in entries.keys():
        if id!=current and id!=next:entries.erase(id)
    if not running.is_empty():
        # Do not let a prefetch hold up the visible page after a backward turn.
        if running!=current and not active.done:
            stop(false)
            cooldown=now+700
            return
        if worker.pid>0 and not worker.poll():return
        finish_job(now)
        return
    var target:=current
    if active.done:
        if next=="" or entries[next].done:return
        target=next
    var item:Dictionary=entries[target]
    if now<int(item.retry_at):return
    index=item.parts.size()
    if index>=item.chunks.size():return
    worker.preferred="Argos" if item.try_argos else r.parallel.engine.preferred
    running=target
    worker.request(r.save_path,str(r.book.id),r.chapter,item.chunks[index])
    item.engine=worker.engine_name
