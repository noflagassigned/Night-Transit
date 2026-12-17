extends RefCounted
## Retain shaped lines for only the active section. All anchors are text offsets.
const Lexicon=preload("res://reading/lexicon.gd")
const SERIF=preload("res://reading/NotoSerif-Regular.ttf")
const ITALIC=preload("res://reading/NotoSerif-Italic.ttf")
const SIZES=[19,21,23,25,27,30,34]
const WIDTHS=[40,49,58,67,76]
const LEADING=[1.0,1.12,1.28]
var pages:=[]
var sheet:=Rect2()
var menu_sheet:=Rect2()
var inset:=0.
var body_width:=0.
var previous:=-1
var following:=-1

func geometry(view:Vector2,options:Dictionary) -> void:
    # Fixed space for shelf and settings keeps the controls reachable even
    # with a very narrow text column. The page itself can be wider or smaller.
    var width:=roundf(view.x*WIDTHS[options.width]/100.)
    sheet=rect_for(view,width,options.focus==1)
    menu_sheet=rect_for(view,742.,options.focus==1)
    if options.side==0 and not options.focus:
        sheet.position.x=view.x-sheet.end.x
        menu_sheet.position.x=view.x-menu_sheet.end.x
    inset=[47.,70.,99.][options.margin]
    body_width=sheet.size.x-inset*2.

func rect_for(view:Vector2,width:float,centered:bool) -> Rect2:
    var w:=minf(width,view.x-48.)
    var h:=minf(view.y-52.,904.)
    var x:=(view.x-w)*.5 if centered else view.x-w-maxf(30.,(view.x-1280.)*.35+40.)
    return Rect2(maxf(24.,roundf(x)),roundf((view.y-h)*.5),w,h)

func typeset(part:Dictionary,options:Dictionary,anchor:int) -> int:
    pages=[]
    var font_size:int=SIZES[options.size]
    var body:Font=SERIF if options.face==0 else ThemeDB.fallback_font
    var italic:Font=ITALIC
    if options.get("dictionary",0)==3 or part.get("han",false):
        body=Lexicon.font(body)
        italic=Lexicon.font(italic)
    var spacing:float=LEADING[options.spacing]
    var top:=73.
    var bottom:=sheet.size.y-65.
    var y:=top
    var page:=[]
    var chunk:=0
    for i in range(1,part.chunks.size()):
        if part.blocks[part.chunks[i]].start>anchor:break
        chunk=i
    var begin:int=part.chunks[chunk]
    var end:int=part.chunks[chunk+1] if chunk+1<part.chunks.size() else part.blocks.size()
    previous=part.blocks[begin].start-1
    following=part.blocks[end].start if end<part.blocks.size() else -1
    for b in range(begin,end):
        var block:Dictionary=part.blocks[b]
        var p:=TextParagraph.new()
        p.width=body_width
        p.alignment=HORIZONTAL_ALIGNMENT_LEFT
        p.break_flags=TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE
        var pt:=font_size+8 if block.heading else font_size
        var from:=0
        var emphasis:=false
        for edge in block.marks:
            if edge>from:p.add_string(block.text.substr(from,edge-from),italic if emphasis else body,pt)
            emphasis=not emphasis
            from=edge
        if from<block.text.length():p.add_string(block.text.substr(from),italic if emphasis else body,pt)
        var count:=p.get_line_count()
        for i in count:
            var line_height:=ceilf(p.get_line_ascent(i)+p.get_line_descent(i))
            var advance:=ceilf(line_height*spacing)
            var needed:=line_height
            if i==0 and (block.heading or count>1):needed+=advance
            if y+needed>bottom and not page.is_empty():
                pages.append(page)
                page=[]
                y=top
            var loc:=p.get_line_range(i)
            page.append({"block":block,"p":p,"n":i,"y":y,"offset":block.start+loc.x,"heading":block.heading})
            y+=advance
        y+=14. if block.heading else roundf(pt*.46)
    if not page.is_empty():pages.append(page)
    return locate(anchor)

func locate(anchor:int) -> int:
    for i in range(pages.size()-1,0,-1):
        if pages[i][0].offset<=anchor:return i
    return 0

func draw(canvas:RID,index:int,ink:Color,title:Color,outline:bool=false) -> void:
    if index>=pages.size():return
    for line in pages[index]:
        var pen:=Vector2(inset,line.y)
        if outline:
            line.p.draw_line_outline(canvas,pen,line.n,2,Color(0.,.008,.016,.88))
        line.p.draw_line(canvas,pen,line.n,title if line.heading else ink)
