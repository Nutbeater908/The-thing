extends Node

# Optional paired runs from the *same* executable. The flag is inert without
# --audit. No external input, save files or writes to game state on disk.
const ORDER:=[false,true,true,false, true,false,false,true]
const STEPS:=136
const WARM:=24
const DT:=1.0/60.
var site
var out:FileAccess
var samples:=[]
var output:String

func _ready():
    if "--audit" not in OS.get_cmdline_user_args():
        get_tree().quit(2)
        return
    run.call_deferred()

func record(s:String):
    print(s)
    out.store_line(s)
    out.flush()

func memory():
    return [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED),
        RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),
        RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED)]

func lap(active:bool,save:bool):
    var gun=site.cannon
    site.defocused=false
    site._capture_mouse(true)
    if gun.physical!=active:gun.toggle_instruments()
    site._reset()
    site.gaze=.126
    site.pitch=-.083
    site._display()
    var last:=0
    var times:=[]
    var draws:=0
    for i in STEPS+WARM:
        # Fixed input trajectory and identical target path in both cases.
        var keys:=Vector2(0.,-1.) if i<66 else (Vector2(.74,0.) if i<105 else Vector2(0.,.8))
        site.advance(DT,keys)
        site._display()
        gun.tick(DT)
        await get_tree().process_frame
        var now:=Time.get_ticks_usec()
        if i>=WARM:
            times.append(now-last)
            draws+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
        last=now
    var deck=gun.overlay.instruments
    if save:
        if (deck!=null and deck.is_visible_in_tree())!=active:record("FAIL switch")
        var row:={"on":active,"time_us":times,"draws":float(draws)/times.size(),"pos":str(site.rig.position),"memory":memory()}
        record("DATA "+JSON.stringify(row))

func run():
    var win=get_window()
    DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
    Engine.max_fps=0
    var folder:=preload("res://showcase/portable.gd").root().path_join("../logs") if not OS.has_feature("editor") else ProjectSettings.globalize_path("res://../logs")
    if not DirAccess.dir_exists_absolute(folder):folder="user://"
    output=folder.path_join("timing-%d-%s.log"%[win.size.x,Time.get_datetime_string_from_system().replace(":","-")])
    out=FileAccess.open(output,FileAccess.WRITE)
    if not out:
        get_tree().quit(3)
        return
    record("GPU "+RenderingServer.get_video_adapter_name()+" "+RenderingServer.get_current_rendering_method()+" "+str(win.size)+" vsync "+str(DisplayServer.window_get_vsync_mode()))
    record("GODOT "+str(Engine.get_version_info().string)+" "+("editor" if OS.has_feature("editor") else "release"))
    win.set_meta("jy04_enabled",false)
    site=load("res://showcase/yard/yard.tscn").instantiate()
    add_child(site)
    site.set_process(false)
    site.set_process_input(false)
    await lap(false,false)
    await lap(false,false)
    record("COLD_BASE "+str(memory()))
    await lap(true,false)
    record("COLD_JY04 "+str(memory()))
    record("ATLAS "+str(site.cannon.overlay.instruments.sheet.get_size())+"  output "+str(win.get_texture().get_image().get_size()))
    await lap(true,false)
    for i in 2:
        for on in ORDER:await lap(on,true)
    record("DONE")
    out.close()
    site.cannon.cancel()
    site.process_mode=Node.PROCESS_MODE_DISABLED
    for n in site.find_children("*","",true,false):
        if n is AudioStreamPlayer3D or n is AudioStreamPlayer or n is AudioStreamPlayer2D:
            n.stop()
            n.stream=null
    await get_tree().create_timer(.27).timeout
    site.queue_free()
    await get_tree().create_timer(.35).timeout
    get_tree().quit()
