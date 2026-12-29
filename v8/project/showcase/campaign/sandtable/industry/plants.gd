extends Node3D

const ROLLING := preload("res://showcase/campaign/sandtable/industry/south_rolling_mill.glb")
const POWER := preload("res://showcase/campaign/sandtable/industry/north_power_works.glb")
const PLUME := preload("res://showcase/campaign/sandtable/industry/vapour.gdshader")
const SOUTH := Vector3(13.47, 0.24, 19.0)
const NORTH := Vector3(13.47, 0.24, 11.0)
const PUFFS := 17

var vapour: ShaderMaterial
var running := true
var elapsed := 0.0

func build() -> void:
    if vapour != null:
        return
    var mill: Node3D = ROLLING.instantiate()
    var station: Node3D = POWER.instantiate()
    mill.name = "SouthRollingMill"
    station.name = "NorthPowerWorks"
    mill.position = SOUTH
    station.position = NORTH
    add_child(mill)
    add_child(station)
    # The glTF contains linear COLOR_0 layers. Opt in explicitly on import.
    for factory in [mill,station]:
        for part in factory.find_children("*","MeshInstance3D",true,false):
            var finish:StandardMaterial3D=part.get_active_material(0).duplicate()
            finish.vertex_color_use_as_albedo=true
            finish.vertex_color_is_srgb=false
            part.material_override=finish
    vapour = ShaderMaterial.new()
    vapour.shader = PLUME
    _exhaust(mill, [
        Vector3(.18, 1.32, -.57),
        Vector3(.49, 1.47, -.57),
        Vector3(.80, 1.23, -.57)
    ], 3)
    _exhaust(station, [
        Vector3(-.87, 1.17, -.57),
        Vector3(-.57, 1.31, -.57),
        Vector3(.48, .92, -.43),
        Vector3(-.16, .84, -.43)
    ], 2)
    set_running(running)

func _exhaust(host: Node3D, outlets: Array[Vector3], steam_first: int) -> void:
    var quad := QuadMesh.new()
    quad.size = Vector2.ONE
    quad.material = vapour
    var batch := MultiMesh.new()
    batch.transform_format = MultiMesh.TRANSFORM_3D
    batch.use_custom_data = true
    batch.mesh = quad
    batch.instance_count = PUFFS * outlets.size()
    for i in outlets.size():
        var steam := i >= steam_first
        for j in PUFFS:
            var k := i * PUFFS + j
            batch.set_instance_transform(k, Transform3D(Basis.IDENTITY, outlets[i]))
            var phase := fposmod((j + .29 * i) / float(PUFFS), 1.0)
            var seed := fposmod(.618 * k + .177 * i, 1.0)
            batch.set_instance_custom_data(k, Color(phase, float(steam), seed, .126 if steam else .203))
    var cloud := MultiMeshInstance3D.new()
    cloud.name = "StackVapour"
    cloud.multimesh = batch
    cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    cloud.extra_cull_margin = 1.9
    host.add_child(cloud)

func set_running(value: bool) -> void:
    running = value
    set_process(value)

func _process(delta: float) -> void:
    if running and vapour != null:
        elapsed += delta
        vapour.set_shader_parameter("seconds", elapsed)
