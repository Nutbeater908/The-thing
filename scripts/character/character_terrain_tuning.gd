extends Resource
## Native character comparison only. Pixels and seconds; edited in the lab scene.
@export var walk_speed: float = 95.0
@export var acceleration: float = 650.0
@export var braking: float = 850.0
## 反向输入时先以该制动率过零。0 沿用普通加速度。
@export var reverse_braking: float = 0.0
@export var jump_speed: float = 350.0
@export var jump_rise_gravity_scale: float = 1.0
@export var jump_fall_gravity_scale: float = 1.0
@export var knockback_decay: float = 420.0
@export var max_knockback: float = 600.0
@export var demo_knockback: Vector2 = Vector2(220.0, -160.0)
