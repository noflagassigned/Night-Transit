extends SceneTree
## Render a storefront title card using the game font and a real cabin view.
## Launch with --resolution 1260x1000. Pass a screenshot and output PNG after --. Run with a graphical display.
var canvas:Control
var scene:ImageTexture
var serif:Font
const AMBER=Color("e7b475")
const DARK=Color("071115")

func _initialize() -> void:
    var args:=OS.get_cmdline_user_args()
    if args.size()!=2:
        quit(1)
        return
    root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
    root.size=Vector2i(1260,1000)
    scene=ImageTexture.create_from_image(Image.load_from_file(args[0]))
    serif=load("res://reading/NotoSerif-Regular.ttf")
    canvas=Control.new()
    root.add_child(canvas)
    canvas.draw.connect(compose)
    save.call_deferred(args[1])

func compose() -> void:
    canvas.draw_rect(Rect2(0,0,1260,1000),DARK)
    canvas.draw_texture_rect(scene,Rect2(-50,-56,1360,850),false)
    for y in range(420,795):
        var ink:=DARK
        ink.a=smoothstep(420.,760.,float(y))
        canvas.draw_rect(Rect2(0,y,1260,1),ink)
    for sign_ in [-1,1]:
        var x:float=630.+sign_*139.
        canvas.draw_line(Vector2(x,661),Vector2(630.+sign_*455.,661),Color("926f48"),2.)
        canvas.draw_colored_polygon(PackedVector2Array([Vector2(x-9,661),Vector2(x,652),Vector2(x+9,661),Vector2(x,670)]),AMBER)
    canvas.draw_string(serif,Vector2(0,681),"02:37",HORIZONTAL_ALIGNMENT_CENTER,1260,60,AMBER)
    canvas.draw_string(serif,Vector2(0,845),"Night Transit",HORIZONTAL_ALIGNMENT_CENTER,1260,149,Color("f7e6c5"))
    canvas.draw_string(ThemeDB.fallback_font,Vector2(0,936),"T H E    A R C H I V E    S T A T E    E D I T I O N",HORIZONTAL_ALIGNMENT_CENTER,1260,31,AMBER)

func save(path:String) -> void:
    await process_frame
    await RenderingServer.frame_post_draw
    var picture:=root.get_texture().get_image()
    if picture.get_size()!=Vector2i(1260,1000):
        push_error("Use --resolution 1260x1000")
        quit(1)
        return
    picture.resize(630,500,Image.INTERPOLATE_LANCZOS)
    quit(0 if picture.save_png(path)==OK else 1)
