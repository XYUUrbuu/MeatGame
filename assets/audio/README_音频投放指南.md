# 音频资产投放与生成指南（`res://assets/audio/`）

本目录用于存放《次元暴走：梗王肉鸽》的全部 **战斗音效（`sfx/`）** 与 **背景音乐（`bgm/`）**，`AudioManager` 已注册为全局 Autoload，放入对应文件后运行即生效。

## 快速使用

- **方式 A**：直接解压 `meatgame_audio_pack.zip` 到项目根目录（已包含全部 19 个 `.wav` 音效与 `bgm_battle_cyberpunk.ogg` 主 BGM，无需再跑脚本）。
- **方式 B**：若只想本地生成 19 个 `.wav` 音效 + 备用循环合成器 BGM，可在项目根目录运行：

```powershell
python tools/generate_audio_assets.py
```

## 文件名 ↔ 游戏事件对照表

- **主战斗 BGM（优先）**：`assets/audio/bgm/bgm_battle_cyberpunk.ogg`
- **备用循环 BGM**：`assets/audio/bgm/bgm_battle_synth.wav`
- **打击音效**：`sfx_hit_normal.wav`、`sfx_hit_crit.wav`、`sfx_hit_super_crit.wav`、`sfx_enemy_kill.wav`、`sfx_player_hurt.wav`
- **武器与主动技**：`sfx_wpn_katana.wav`、`sfx_wpn_sword_wave.wav`、`sfx_wpn_keycap.wav`、`sfx_wpn_muyu.wav`、`sfx_wpn_truck.wav`、`sfx_skill_coffee.wav`、`sfx_skill_mute.wav`
- **机制与 UI**：`sfx_dash.wav`、`sfx_graze.wav`、`sfx_xp_pickup.wav`、`sfx_level_up.wav`、`sfx_weapon_evolve.wav`、`sfx_ult_cutin.wav`、`sfx_ui_click.wav`
