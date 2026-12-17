extends Control
## Draw the shelf and page in display coordinates, independent of the 3D scale.
const Layout=preload("res://reading/layout.gd")
const GOLD=Color("deb073")
const CREAM=Color("f2dfbd")
const SAGE=Color("a1b9ad")
const RULE=Color("61523c")
const RED=Color("a85639")
const CLOTH=[Color("365451"),Color("753c32"),Color("404f69"),Color("664832"),Color("384c42")]
@onready var r=get_parent()
var hits:=[]
var base:=Vector2.ZERO
var w:=0.
var h:=0.
var halo:=GradientTexture2D.new()

func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter=Control.MOUSE_FILTER_IGNORE
    var ramp:=Gradient.new()
    ramp.colors=PackedColorArray([Color(.61,.38,.15,.125),Color(.18,.1,.03,.0)])
    halo.gradient=ramp
    halo.fill=GradientTexture2D.FILL_RADIAL
    halo.fill_from=Vector2(.1,0.)
    halo.fill_to=Vector2(.93,.70)
    halo.width=512
    halo.height=512

func box(rect:Rect2,col:Color,radius:int=0,shade:int=0) -> void:
    if not radius and not shade:
        draw_rect(rect,col)
        return
    var style:=StyleBoxFlat.new()
    style.set_corner_radius_all(radius)
    style.bg_color=col
    style.shadow_size=shade
    style.shadow_color=Color(0,0,0,.62)
    draw_style_box(style,rect)

func line(a:Vector2,b:Vector2,col:Color=RULE,thick:float=1.) -> void:
    draw_line(a,b,col,thick,true)

func text(x:float,y:float,s:String,pt:int,col:Color=CREAM,width:float=-1.,
          align:=HORIZONTAL_ALIGNMENT_LEFT,font:Font=null) -> void:
    if font==null:font=ThemeDB.fallback_font
    if not s.is_empty() and Layout.Lexicon.chinese(s[0]):font=Layout.Lexicon.font(font)
    if width>0. and font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x>width:
        var lo:=0
        var hi:=s.length()
        while hi>lo:
            var mid:=(lo+hi+1)/2
            if font.get_string_size(s.left(mid)+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x<=width:lo=mid
            else:hi=mid-1
        s=s.left(lo)+"…"
    draw_string(font,Vector2(roundf(x),roundf(y)),s,align,width,pt,col)

func hit(x:float,y:float,width:float,height:float,action:String,idx:int=-1) -> void:
    hits.append({"rect":Rect2(base+Vector2(x,y),Vector2(width,height)),"action":action,"index":idx})

func diamond(x:float,y:float,rad:float,col:Color=GOLD) -> void:
    draw_colored_polygon(PackedVector2Array([Vector2(x-rad,y),Vector2(x,y-rad),Vector2(x+rad,y),Vector2(x,y+rad)]),col)

func rule(y:float) -> void:
    line(Vector2(44,y),Vector2(w*.5-15,y))
    line(Vector2(w*.5+15,y),Vector2(w-44,y))
    diamond(w*.5,y,4.)
    diamond(w*.5-10.,y,1.6)
    diamond(w*.5+10.,y,1.6)

func cross(action:String) -> void:
    for k in [-1,1]:line(Vector2(w-57,37-7*k),Vector2(w-43,37+7*k),SAGE,1.7)
    hit(w-82,0,82,74,action)

func binding(reading:bool) -> void:
    var rect:=Rect2(0,0,w,h)
    box(rect.grow(8),Color("121414"),9,32)
    box(Rect2(-11,-5,w+16,h+14),Color("392e23") if reading else Color("152c29"),6)
    # Layered page edges and a rounded cloth hinge at the left.
    for i in 5:
        var shade:=Color("756148") if i%2==0 else Color("463829")
        box(Rect2(i,5-i,w,h),shade,4)
    box(rect,Color("171612") if reading else Color("0a1819"),4)
    draw_texture_rect(halo,rect,false)
    for x in range(1,23):
        var k:=float(x)/22.
        line(Vector2(x,0),Vector2(x,h),Color(0,0,0,.66*(1.-k)*(1.-k)))
    line(Vector2(13,2),Vector2(13,h-2),Color("6d52364a"))
    line(Vector2(18,2),Vector2(18,h-2),Color("00000058"))
    for y in range(9,int(h)-6,11):
        line(Vector2(-5,y),Vector2(-5,y+5),Color("a481524f"))

func cloth(x:float,y:float,width:float,height:float,col:Color) -> void:
    var rect:=Rect2(x,y,width,height)
    box(rect.grow(2),Color("100d09"),3,5)
    box(Rect2(x+2,y+2,width,height),Color("97856b"),2)
    box(rect,col,2)
    line(Vector2(x+width*.10,y),Vector2(x+width*.10,y+height),col.darkened(.45),2.)
    line(Vector2(x+width*.13,y),Vector2(x+width*.13,y+height),col.lightened(.12))
    draw_rect(Rect2(x+width*.22,y+height*.08,width*.68,height*.84),Color("d9b577bf"),false)
    var c:=Vector2(x+width*.56,y+height*.43)
    var u:=width/100.
    draw_circle(c+Vector2(9,-9)*u,10*u,GOLD,true,-1.,true)
    draw_circle(c+Vector2(5,-12)*u,9*u,col,true,-1.,true)
    for j in 3:
        var ridge:=PackedVector2Array()
        for i in 51:
            var v:=float(i)-25.
            ridge.append(c+Vector2(v,absf(v-j*7.+9.)*.53+float(j)*6.)*u)
        draw_polyline(ridge,GOLD,maxf(.7,u*.7),true)
    if width>100:
        for star in [Vector2(-16,-22),Vector2(-9,-13),Vector2(22,-29),Vector2(-18,-31)]:
            diamond(c.x+star.x*u,c.y+star.y*u,1.5)
        # A little night train stamped into the cover below the ridgeline.
        for i in 3:
            var xx:float=-23.+i*15.5
            draw_rect(Rect2(c+Vector2(xx,30)*u,Vector2(14.,6.)*u),GOLD,false)
            for j in 4:box(Rect2(c+Vector2(xx+1.8+j*3.,32.)*u,Vector2(1.7,1.8)*u),GOLD)
        for j in 2:
            line(c+Vector2(-24,38+j*2)*u,c+Vector2(24,38+j*2)*u,Color("ceaf77a6"))
        diamond(c.x,c.y+height*.38,4.)

func _draw() -> void:
    if not r or not r.visible:return
    hits=[]
    if r.mode=="glance":return
    var preview:bool=r.mode=="display"
    var page:bool=preview or r.mode=="page"
    var leaf:Rect2=r.page_rect() if page else r.layout.menu_sheet
    base=leaf.position
    w=r.layout.sheet.size.x if page else leaf.size.x
    h=r.layout.sheet.size.y if page else leaf.size.y
    var focus:bool=r.full_black()
    var brightness:float=float(r.prefs.light)*.1
    self_modulate=Color(brightness,brightness,brightness,1)
    if focus:draw_rect(Rect2(Vector2.ZERO,size),Color.BLACK)
    elif not page or r.prefs.paper==r.PAPER:
        draw_rect(Rect2(Vector2.ZERO,size),Color(0.,.01,.02,.12))
    draw_set_transform(base,0.,Vector2.ONE*(leaf.size.x/w))
    if page:
        if not focus:
            if r.prefs.paper==r.PAPER:binding(true)
            elif r.prefs.paper==r.OLED:draw_rect(Rect2(0.,0.,w,h),Color.BLACK)
        if not preview and r.narrator.running and r.narrator.prefs.highlight and not r.narrator.sample:
            highlight_sentence()
        if r.text_only() and r.controls_time<=0.:
            r.layout.draw(get_canvas_item(),r.page,CREAM,GOLD,true)
        else:leaf_text(focus)
        if preview:
            hits.clear()
            display_panel()
            return
    else:
        if not focus:binding(false)
        match r.mode:
            "shelf":shelf()
            "options":tools()
            "narrate":narration()
            "chapters","marks":contents()
    if r.note_time>0.:
        var length:=minf(w-80.,ThemeDB.fallback_font.get_string_size(r.note,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+44.)
        var xx:=(w-length)*.5
        box(Rect2(xx,h-66,length,50),Color("213230"),5,6)
        text(xx+10,h-34,r.note,17,CREAM,length-20,HORIZONTAL_ALIGNMENT_CENTER)

func display_panel() -> void:
    w=r.DISPLAY_SIZE.x
    h=r.DISPLAY_SIZE.y
    base=Vector2(32. if r.prefs.side else size.x-w-32.,roundf((size.y-h)*.5))
    draw_set_transform(base)
    box(Rect2(0,0,w,h),Color("0a1619"),9,24)
    draw_rect(Rect2(5,5,w-10,h-10),Color("514632"),false)
    badge(29,37,"R E A D I N G     /     0 2 : 3 7")
    cross("back")
    text(27,77,"Page & window",29,CREAM,w-45,HORIZONTAL_ALIGNMENT_LEFT,Layout.SERIF)
    rule(98)
    for i in r.DISPLAY.size():
        var y:float=109.+i*47.
        var key:String=r.DISPLAY[i]
        if i==r.index:
            box(Rect2(19,y+1,w-38,45),Color("213330"),4)
            diamond(29,y+23.,3.)
        var action:bool=key not in r.LIMITS
        text(42,y+29.,r.DISPLAY_LABELS[i],17,CREAM if not action else GOLD)
        if not action:
            text(207,y+30.,"‹",22,GOLD)
            text(222,y+29.,r.setting(key),16,GOLD,131,HORIZONTAL_ALIGNMENT_CENTER)
            hit(186,y,99,47,"left",i)
            hit(285,y,105,47,"right",i)
        text(w-49,y+30.,"›",22,GOLD)
        hit(19,y,w-38,47,"ok",i)
    line(Vector2(27,493),Vector2(w-27,493))
    var hint:="D-pad   Adjust     ·     B   Resume reading"
    match r.DISPLAY[r.index]:
        "pane":hint="L3 or V switches the view as you read."
        "paper":
            if r.prefs.paper==r.CLEAR:hint="Tap the top or bottom to show controls."
        "blur":hint="Blur switches to transparent text."
        "glance":hint="Hide the text. Tap or press A to return."
    text(27,525,hint,15,SAGE,w-52,HORIZONTAL_ALIGNMENT_CENTER)

func badge(x:float,y:float,title:String) -> void:
    diamond(x+4,y-5,4)
    text(x+20,y,title,14,GOLD)

func edition(x:float,y:float,id:int) -> void:
    # Foil-stamped cloth bindings. Personal EPUBs retain the sleeper motif.
    var c:Color=CLOTH[id]
    box(Rect2(x+2,y+2,42,56),Color("756451"),2,3)
    box(Rect2(x,y,42,56),c,2)
    line(Vector2(x+4,y),Vector2(x+4,y+56),c.darkened(.45),2.)
    draw_rect(Rect2(x+8,y+4,30,48),Color("caad74aa"),false)
    var p:=Vector2(x+23,y+21)
    match id:
        0,4:
            draw_circle(p,8,GOLD,false,1.2,true)
            draw_arc(p,5,0.,PI,16,GOLD,1.,true)
            diamond(p.x,p.y-2,1.7)
        1:
            for j in 3:
                var a:=p+Vector2(0,4*j-2)
                draw_polyline(PackedVector2Array([a+Vector2(-9,2),a+Vector2(0,-7),a+Vector2(9,2)]),GOLD,1.,true)
        2:
            draw_rect(Rect2(p-Vector2(6,9),Vector2(12,18)),GOLD,false)
            line(p+Vector2(-2,-7),p+Vector2(-2,7),GOLD)
            diamond(p.x+3,p.y,1.5)
        3:
            for j in 3:
                draw_arc(p,3.+3.*j,-PI*.8,PI*.8,24,GOLD,1.,true)
    text(x+9,y+46,["I","II","III","IV","I · ES"][id],10,GOLD,28,HORIZONTAL_ALIGNMENT_CENTER,Layout.SERIF)

func shelf() -> void:
    var archive:bool=r.archive_open
    var has_collection:bool=not r.collection.is_empty()
    badge(48,46,"N O F L A G A S S I G N E D     ·     0 2 : 3 7" if has_collection else "N I G H T    T R A N S I T      /      0 2 : 3 7")
    if has_collection:
        var swap:="‹    My books    ›" if archive else "‹    Archive State    ›"
        box(Rect2(w-262,17,182,41),Color("253931"),4)
        text(w-262,44,swap,17,GOLD,182,HORIZONTAL_ALIGNMENT_CENTER)
        hit(w-262,14,182,47,"change_shelf")
    cross("close")
    text(46,102,"The Archive State" if archive else ("My books" if has_collection else "Reading shelf"),36,CREAM,w-210,HORIZONTAL_ALIGNMENT_LEFT,Layout.SERIF)
    var count:int=r.rows.size()
    text(w-205,98,str(count)+("  BOOK" if count==1 else "  BOOKS"),15,SAGE,155,HORIZONTAL_ALIGNMENT_RIGHT)
    rule(127)
    var bottom:=h-162.
    if count<2:
        var cy:float=(bottom+127.)*.5
        var col:Color=CLOTH[0]
        cloth(76,cy-120,162,234,col)
        var x:=282.
        var span:float=w-x-48
        if count==1:
            var entry:Dictionary=r.rows[0]
            var fraction:=fraction_for(entry)
            text(x,cy-76,"CONTINUE READING" if fraction>0. else "ON YOUR SHELF",14,GOLD)
            var title:=TextParagraph.new()
            title.width=span
            title.max_lines_visible=2
            title.add_string(entry.title,Layout.SERIF,27)
            title.draw(get_canvas_item(),Vector2(x,cy-59),CREAM)
            text(x,cy+39,entry.author if entry.error=="" else "Unsupported edition",17,SAGE,span)
            var action:="Open book" if fraction==0 else "Resume    ·    %d%%"%roundi(fraction*100.)
            if entry.error!="":action="Check book"
            box(Rect2(x,cy+64,224,50),Color("2c4138"),4)
            text(x+19,cy+96,action,18,CREAM,173)
            text(x+194,cy+97,"›",23,GOLD)
            hit(42,138,w-84,bottom-140,"ok",0)
        else:
            text(x,cy-32,"Looking for books…" if r.worker else "A shelf of your own",27,CREAM,span,HORIZONTAL_ALIGNMENT_LEFT,Layout.SERIF)
            text(x,cy+20,"Add a DRM-free EPUB to begin.",18,SAGE,span)
    else:
        var row_h:float=(bottom-134.)/r.SHELF_ROWS
        var first:int=int(r.selected/r.SHELF_ROWS)*r.SHELF_ROWS
        for i in range(first,mini(first+r.SHELF_ROWS,count)):
            var y:float=134.+(i-first)*row_h
            var entry:Dictionary=r.rows[i]
            var cy:float=y+row_h*.5
            var fraction:=fraction_for(entry)
            if i==r.selected:
                box(Rect2(39,y+2,w-78,row_h-4),Color("253932"),3)
                box(Rect2(39,y+5,3,row_h-10),GOLD)
            var number:int=r.Archive.EDITIONS.keys().find(entry.id)
            if archive:
                edition(61.,cy-28.,number)
            else:cloth(64,cy-26,36,51,CLOTH[abs(entry.title.hash())%CLOTH.size()])
            var width:=w-247.
            var pt:=21
            while pt>15 and Layout.SERIF.get_string_size(entry.title,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x>width:pt-=1
            text(125,cy-2,entry.title,pt,CREAM,width,HORIZONTAL_ALIGNMENT_LEFT,Layout.SERIF)
            var credit:String=entry.author if entry.error=="" else "Unsupported edition"
            if archive:credit+="     ·     "+("Español" if entry.get("language","")=="es" else "English")
            text(125,cy+22,credit,16,SAGE,w-264)
            text(w-160,cy+6,"%d%%"%roundi(fraction*100.) if fraction>0. else "›",18,GOLD,93,HORIZONTAL_ALIGNMENT_RIGHT)
            hit(36,y,w-72,row_h,"ok",i)
    line(Vector2(44,bottom+5),Vector2(w-44,bottom+5))
    text(50,bottom+37,"←   →     Switch shelves     ·     A   Read or resume" if has_collection else "Drop EPUBs into the Books folder beside the game.",17,SAGE,w-190)
    if count>r.SHELF_ROWS:pager(bottom+34,int(r.selected/r.SHELF_ROWS),ceili(float(count)/r.SHELF_ROWS))
    for i in 2:
        var x:=50.+i*256.
        box(Rect2(x,bottom+52,239,46),Color("1d302c"),4)
        text(x+16,bottom+82,["X    Import EPUB","Y    Open Books folder"][i],17,CREAM,214)
        hit(x,bottom+50,239,51,"mark" if i==0 else "focus")
    text(w-166,bottom+82,"Refresh",17,GOLD,111,HORIZONTAL_ALIGNMENT_RIGHT)
    hit(w-175,bottom+50,133,51,"refresh")
    var hint:="A   Read      ·      B   Back      ·      LB / RB   Browse"
    if r.job=="open":hint="Opening book…"
    if r.job=="copy":hint="Adding books…"
    text(50,h-26,hint,15,SAGE,w-100)

func fraction_for(entry:Dictionary) -> float:
    var item=r.history.get(entry.id,{})
    if item is Dictionary and str(item.get("fraction",0)).is_valid_float():
        return clampf(float(item.get("fraction",0)),0.,1.)
    return 0.

func pager(y:float,i:int,count:int) -> void:
    text(w-180,y,"‹    %d / %d    ›"%[i+1,count],17,GOLD,135,HORIZONTAL_ALIGNMENT_CENTER)
    hit(w-182,y-29,66,48,"prev")
    hit(w-116,y-29,75,48,"next")

func leaf_text(focus:bool) -> void:
    if r.text_only():
        box(Rect2(22,0,w-44,58),Color(.01,.02,.02,.87),4)
        box(Rect2(22,h-54,w-44,54),Color(.01,.02,.02,.87),4)
    var on:bool=r.flag()>=0
    var x:=w-69.
    if on:
        draw_colored_polygon(PackedVector2Array([Vector2(x-15,-3),Vector2(x+15,-3),Vector2(x+15,59),Vector2(x,49),Vector2(x-15,59)]),RED)
        diamond(x,28,4.,CREAM)
    else:
        draw_polyline(PackedVector2Array([Vector2(x-8,20),Vector2(x+8,20),Vector2(x+8,42),Vector2(x,36),Vector2(x-8,42),Vector2(x-8,20)]),GOLD,1.35,true)
    hit(x-32,0,75,63,"mark")
    text(48,38,"‹    Shelf",16,SAGE)
    hit(25,0,106,63,"shelf")
    if r.narrator.running:
        text(132,39,"Read aloud    ·    "+r.narrator.status,17,GOLD,w-264,HORIZONTAL_ALIGNMENT_CENTER)
        hit(132,2,w-264,56,"narrate")
    else:
        text(132,39,r.book.title,18,GOLD,w-264,HORIZONTAL_ALIGNMENT_CENTER,Layout.ITALIC)
        hit(132,2,w-264,56,"ok")
    rule(57)
    r.layout.draw(get_canvas_item(),r.page,CREAM,GOLD,r.text_only())
    var chapter:String=r.book.sections[r.chapter].title
    var by:=h-53.
    line(Vector2(46,by),Vector2(w-46,by))
    var to:float=46.+(w-92.)*r.progress()
    line(Vector2(46,by),Vector2(to,by),GOLD,1.5)
    diamond(to,by,3.)
    var counter:=minf(w*.5,w-275.)
    text(48,h-21,chapter,15,SAGE,counter-119.)
    var folio:="%d   /   %d"%[r.page+1,r.layout.pages.size()]
    if r.layout.previous>=0 or r.layout.following>=0:folio="%d%%"%roundi(r.progress()*100.)
    text(counter-66,h-20,folio,17,GOLD,132,HORIZONTAL_ALIGNMENT_CENTER,Layout.SERIF)
    text(w-217,h-21,"Aa",17,SAGE,44,HORIZONTAL_ALIGNMENT_CENTER)
    text(w-163,h-21,"Radio",16,SAGE,60,HORIZONTAL_ALIGNMENT_CENTER)
    text(w-94,h-21,"Menu",16,SAGE,58,HORIZONTAL_ALIGNMENT_CENTER)
    hit(w-168,h-53,68,53,"radio")
    hit(w-100,h-53,88,53,"menu")
    hit(38,h-53,w-206,53,"ok")
    if not focus and not r.text_only() and r.mode=="page" and r.help_time>0. and maxf(base.x,size.x-base.x-w)>420.:
        var alpha:=clampf(r.help_time*2.,0.,1.)
        var anchor:=size.y-base.y-136.
        var tip_x:=31.-base.x if r.prefs.side else size.x-base.x-413.
        box(Rect2(tip_x,anchor,382,107),Color(.025,.048,.054,.86*alpha),6)
        text(tip_x+17,anchor+30,"LB / RB   Turn page     ·     A   Reading menu",16,Color(CREAM,alpha))
        text(tip_x+17,anchor+56,"Left stick   ·   A   Define   ·   Hold A   Translate",16,Color(SAGE,alpha))
        text(tip_x+17,anchor+82,"X   Mark    ·    Y   Focus    ·    Start   Settings",16,Color(SAGE,alpha))

func tools() -> void:
    badge(48,41,"R E A D I N G     /     0 2 : 3 7")
    cross("back")
    text(46,90,r.book.title,28,CREAM,w-102,HORIZONTAL_ALIGNMENT_LEFT,Layout.SERIF)
    rule(112)
    var step:float=(h-182.)/r.TOOLS.size()
    for i in r.TOOLS.size():
        var y:float=123.+step*i
        var cy:float=y+step*.5
        var key:String=r.TOOLS[i]
        if r.index==i:
            box(Rect2(40,y+1,w-80,step-2),Color("293932"),3)
            diamond(55,cy,3.)
        text(73,cy+6,r.LABELS[i],18,CREAM,w*.44)
        if key in r.LIMITS:
            text(w-311,cy+7,"‹",22,GOLD)
            text(w-285,cy+6,r.setting(key),18,GOLD,181,HORIZONTAL_ALIGNMENT_CENTER)
            text(w-82,cy+7,"›",22,GOLD)
            hit(w-346,y,118,step,"left",i)
            hit(w-228,y,190,step,"right",i)
        else:
            var count:="  ›"
            if key=="chapters":count="%d    ›"%r.book.sections.size()
            if key=="display":count=r.setting("paper")+"    ›"
            if key=="narrate":count="N    ·    Narration    ›"
            if key=="parallel":count="English → Chinese    ›"
            if key=="marks":count="%d    ›"%r.marks.size()
            text(w-267,cy+6,count,19,GOLD,198,HORIZONTAL_ALIGNMENT_RIGHT)
        hit(40,y,w-80,step,"ok",i)
    line(Vector2(44,h-53),Vector2(w-44,h-53))
    text(50,h-21,"Left stick   Point at a word     ·     A   Select     ·     B   Return",16,SAGE,w-100)

func highlight_sentence() -> void:
    var part:Dictionary=r.narrator.current
    if not part or r.chapter!=part.chapter:return
    var ts:=TextServerManager.get_primary_interface()
    for row in r.layout.pages[r.page]:
        var span:Vector2i=row.p.get_line_range(row.n)
        var a:=maxi(span.x,part.at-row.block.start)
        var b:=mini(span.y,part.end-row.block.start)
        if b<=a:continue
        for v in ts.shaped_text_get_selection(row.p.get_line_rid(row.n),a,b):
            box(Rect2(r.layout.inset+v.x-2,row.y,v.y-v.x+4,row.p.get_line_ascent(row.n)+row.p.get_line_descent(row.n)),Color(.99,.66,.22,.19),3)

func narration() -> void:
    var n=r.narrator
    badge(48,41,"N I G H T    R E A D E R     /     0 2 : 3 7")
    cross("back")
    text(46,88,"Read aloud",30,CREAM,290,HORIZONTAL_ALIGNMENT_LEFT,Layout.SERIF)
    var status:String=n.status
    if status=="":status="Ready" if n.Speech.installed() or n.prefs.system else "Run Set up narration.cmd"
    text(260,85,status,16,SAGE,w-306,HORIZONTAL_ALIGNMENT_RIGHT)
    rule(107)
    var step:float=(h-175.)/n.ROWS.size()
    for i in n.ROWS.size():
        var y:float=116.+step*i
        var cy:=y+step*.5
        var adjustable:bool=i in [2,3,5,6,7,8,10,11,12,13,14]
        if r.index==i:
            box(Rect2(40,y+1,w-80,step-2),Color("293932"),3)
            diamond(55,cy,3.)
        text(73,cy+6,n.ROWS[i],18,CREAM,w*.44)
        text(w-322,cy+6,n.value(i),17,GOLD,232,HORIZONTAL_ALIGNMENT_CENTER)
        if adjustable:
            text(w-348,cy+6,"‹",22,GOLD)
            text(w-74,cy+6,"›",22,GOLD)
            hit(w-374,y,167,step,"left",i)
            hit(w-207,y,168,step,"right",i)
        hit(40,y,w-80,step,"ok",i)
    line(Vector2(44,h-53),Vector2(w-44,h-53))
    text(50,h-21,"X   Play / pause     ·     LB / RB   Sentence     ·     B   Read along",16,SAGE,w-100)

func contents() -> void:
    var marking:bool=r.mode=="marks"
    badge(48,41,"R E A D I N G     /     0 2 : 3 7")
    cross("back")
    text(46,89,"Bookmarks" if marking else "Chapters",30,CREAM,w-180,HORIZONTAL_ALIGNMENT_LEFT,Layout.SERIF)
    rule(112)
    var first:int=int(r.index/r.LIST_ROWS)*r.LIST_ROWS
    var count:int=r.marks.size() if marking else r.book.sections.size()
    var step:float=(h-193.)/r.LIST_ROWS
    for i in range(first,mini(first+r.LIST_ROWS,count)):
        var y:float=128.+(i-first)*step
        var cy:float=y+step*.5
        var c:int=r.marks[i][0] if marking else i
        var section:Dictionary=r.book.sections[c]
        if r.index==i:box(Rect2(39,y+1,w-78,step-2),Color("293932"),3)
        text(58,cy+6,"%02d"%(i+1),17,GOLD,58)
        text(120,cy+7,section.title,20,CREAM,w-269,HORIZONTAL_ALIGNMENT_LEFT,Layout.SERIF)
        if marking:
            var span:float=float(section.start+r.marks[i][1])/r.book.length
            text(w-148,cy+6,"%d%%"%roundi(span*100.),17,SAGE,83,HORIZONTAL_ALIGNMENT_RIGHT)
        elif c==r.chapter:diamond(w-78,cy,5.)
        hit(39,y,w-78,step,"ok",i)
    line(Vector2(44,h-56),Vector2(w-44,h-56))
    text(48,h-22,"LB / RB   Browse     ·     A   Read     ·     B   Back",16,SAGE)
    pager(h-22,int(r.index/r.LIST_ROWS),ceili(float(count)/r.LIST_ROWS))
