class_name EnemyBullet
extends Sprite2D
## Hostile projectile. Flies straight through terrain and hurts the player.

var game: Game
var vel := Vector2.ZERO
var damage := 5.0
var life := 4.5
var radius := 3.0


func _ready() -> void:
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = m
	z_index = 6


func _physics_process(delta: float) -> void:
	global_position += vel * delta
	rotation += delta * 8.0
	life -= delta
	var p := game.player
	if not p.dead and global_position.distance_to(p.global_position) < radius + 6.0:
		p.take_damage(damage, false, "bullet")
		queue_free()
		return
	if life <= 0.0:
		queue_free()
