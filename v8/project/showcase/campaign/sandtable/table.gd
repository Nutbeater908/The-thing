extends Node3D
## Static scale model of the same 30 x 30 km operational grid. All unit positions,
## combat, ownership and orders are drawn by the campaign's live overlay.
var land=preload("terrain/land.gd").new()
var network=preload("transport/network.gd").new()
var works=preload("industry/plants.gd").new()

func _ready():
    var t:=Time.get_ticks_msec()
    _lighting()
    add_child(land)
    land.build()
    add_child(works)
    works.build()
    var towns=preload("sites/towns.gd").new()
    add_child(towns)
    towns.build(land)
    add_child(network)
    network.build(land)
    var details=preload("sites/country.gd").new()
    add_child(details)
    details.build(land,network)
    var forest=preload("terrain/forest.gd").new()
    add_child(forest)
    forest.build()
    var base=preload("plinth/case.gd").new()
    add_child(base)
    base.build(land)
    for layer in [land,network,works]:layer.set_running(false)
    print("THEATER RELIEF ",Time.get_ticks_msec()-t,"ms")

func _lighting():
    var backdrop:=WorldEnvironment.new()
    var env:=Environment.new()
    env.background_mode=Environment.BG_COLOR
    env.background_color=Color("191c1a")
    env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color=Color("ccdaf0")
    var gl:=RenderingServer.get_current_rendering_method()=="gl_compatibility"
    env.ambient_light_energy=.54 if gl else .32
    env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
    env.tonemap_mode=Environment.TONE_MAPPER_LINEAR if gl else Environment.TONE_MAPPER_FILMIC
    env.tonemap_exposure=1.01
    env.tonemap_white=4.35
    env.adjustment_enabled=true
    env.adjustment_contrast=.94 if gl else 1.08
    env.adjustment_saturation=.82 if gl else .91
    backdrop.environment=env
    add_child(backdrop)
    var sun:=DirectionalLight3D.new()
    add_child(sun)
    sun.light_color=Color("ffdfbb")
    sun.light_energy=1.22 if gl else 1.61
    sun.shadow_enabled=true
    sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
    sun.directional_shadow_max_distance=100.
    sun.shadow_bias=.016
    sun.shadow_normal_bias=.30
    sun.look_at(Vector3(.82,-.62,.34),Vector3.UP)
    var fill:=DirectionalLight3D.new()
    add_child(fill)
    fill.light_color=Color("b2d4eb")
    fill.light_energy=.245
    fill.look_at(Vector3(-.75,-.34,-.5),Vector3.UP)
