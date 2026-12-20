class_name EnemySlime
extends EnemyBase
## 摸鱼史莱姆（普通杂兵：缓慢追击 + 群体分离力 + 受击击退与果冻弹性压扁）。

const ART_PATH_SLIME: String = "res://assets/art/spr_enemy_slime.png"

var _hop_phase: float = 0.0

func _init() -> void:
	max_hp = 115.0
	move_speed = 112.0
	contact_damage = 14.0
	hit_radius_px = 19.0
	separation_radius_px = 46.0
	separation_strength = 150.0
	knockback_resistance = 0.0

func _ready() -> void:
	super._ready()
	_hop_phase = float(get_instance_id() % 628) * 0.01

func _update_behavior(dt: float, separation: Vector2) -> void:
	super._update_behavior(dt, separation)
	_hop_phase += dt * 7.2

func _update_visuals(_dt: float) -> void:
	if body_sprite == null:
		return
	var wave: float = sin(_hop_phase)
	var jelly: Vector2 = Vector2(1.0 + wave * 0.11, 1.0 - wave * 0.11)
	var hop_y: float = -maxf(-wave, 0.0) * 5.5
	body_sprite.scale = _squash_scale * jelly * _sprite_base_scale
	body_sprite.offset = _base_sprite_offset + Vector2(0.0, hop_y)

func _on_damaged_feedback() -> void:
	trigger_squash(Vector2(1.42, 0.62))

func _get_default_placeholder_texture() -> Texture2D:
	return PlaceholderArt.get_slime_texture()

func _get_drop_in_art_path() -> String:
	return ART_PATH_SLIME

func _get_hazard_source_id() -> StringName:
	return &"enemy_slime"

func _reset_subclass_for_pool() -> void:
	_hop_phase = float(get_instance_id() % 628) * 0.01
