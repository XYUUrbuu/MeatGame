extends Node
## 全局事件总线 Autoload（严格对齐 GDD v2.1 附录 A.3 的 10 个标准强类型信号）。
##
## 本单例处于依赖树最底层，不依赖任何业务模块。
## 调用方必须遵守附录 A.3 中“唯一允许的调用者（Emitter）”约定。

## 敌人受到伤害时发出（Emitter: DamagePipeline）。
@warning_ignore("unused_signal")
signal enemy_hit(enemy: Node2D, ctx: AttackContext, final_damage: float, is_crit: bool)

## 敌人被击杀时发出（Emitter: HealthComponent / DamagePipeline）。
@warning_ignore("unused_signal")
signal enemy_killed(enemy: Node2D, ctx: AttackContext, world_pos: Vector2)

## 武器发起一次释放时发出（Emitter: WeaponController）。
@warning_ignore("unused_signal")
signal weapon_cast(weapon_id: StringName, origin: Vector2, dir: Vector2)

## 武器主攻击命中目标时发出（Emitter: DamagePipeline）。
@warning_ignore("unused_signal")
signal weapon_hit(weapon_id: StringName, target: Node2D, ctx: AttackContext)

## 暴击或超暴击命中时发出（Emitter: DamagePipeline）。
@warning_ignore("unused_signal")
signal crit_triggered(target: Node2D, ctx: AttackContext, is_super_crit: bool)

## 极限擦弹通过全部防刷校验后发出（Emitter: GrazeSystem）。
@warning_ignore("unused_signal")
signal graze_success(hazard_id: int, is_boss: bool, energy_gained: float, world_pos: Vector2)

## 玩家手动释放觉醒奥义时发出（Emitter: PlayerController）。
@warning_ignore("unused_signal")
signal ultimate_cast(character_id: StringName)

## 玩家受到实际伤害时发出（Emitter: PlayerController）。
@warning_ignore("unused_signal")
signal player_damaged(amount: float, remaining_hp: float, source_id: StringName)

## 遗物效果成功触发时发出（Emitter: RelicManager）。
@warning_ignore("unused_signal")
signal relic_triggered(relic_id: StringName, world_pos: Vector2)

## 武器达成 Lv.5 + 钥匙遗物完成超进化时发出（Emitter: WeaponController）。
@warning_ignore("unused_signal")
signal weapon_evolved(old_weapon_id: StringName, new_weapon_id: StringName)
