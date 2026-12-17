extends RefCounted
## One pass through the current station or playlist. Keep one adjacent pass
## for back/forward at a boundary. Never shuffle a shared catalogue in place.
var rng:=RandomNumberGenerator.new()
var source:Array
var order:Array
var cursor:=0
var previous:Array=[]
var following:Array=[]

func _init(pool:Array,id:int,saved:Variant=null) -> void:
    rng.randomize()
    reset(pool,id,saved)

func valid(saved:Variant) -> bool:
    if not (saved is Array) or saved.size()!=source.size():return false
    for id in saved:
        if not (id is int) or not source.has(id) or saved.count(id)!=1:return false
    return true

func reset(pool:Array,id:int,saved:Variant=null) -> void:
    source=pool
    previous=[]
    following=[]
    if valid(saved):
        order=saved.duplicate()
    else:
        order=deal()
        # Toggle or tune without interrupting the current recording.
        var index:=order.find(id)
        order[index]=order[0]
        order[0]=id
    cursor=order.find(id)

func deal(avoid:int=-1,backwards:bool=false) -> Array:
    var result:=source.duplicate()
    for i in range(result.size()-1,0,-1):
        var j:=rng.randi_range(0,i)
        var swap:int=result[i]
        result[i]=result[j]
        result[j]=swap
    var edge:=result.size()-1 if backwards else 0
    if result.size()>1 and result[edge]==avoid:
        var other:=(edge+rng.randi_range(1,result.size()-1))%result.size()
        result[edge]=result[other]
        result[other]=avoid
    return result

func select(pool:Array,id:int) -> void:
    if source!=pool:
        reset(pool,id)
        return
    if order[cursor]==id:return
    # A direct library pick moves up an unheard piece. Replaying a known
    # piece leaves all unheard ones queued. Ordinary skips already moved.
    var at:=order.find(id)
    order.remove_at(at)
    if at>cursor:cursor+=1
    order.insert(cursor,id)
    following=[]

func step(way:int) -> int:
    if way>0 and cursor==order.size()-1:
        previous=order
        order=following if not following.is_empty() else deal(previous[-1])
        following=[]
        cursor=0
    elif way<0 and cursor==0:
        following=order
        order=previous if not previous.is_empty() else deal(following[0],true)
        previous=[]
        cursor=order.size()-1
    else:
        cursor+=way
    return order[cursor]
