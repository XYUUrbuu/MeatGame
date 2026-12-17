# 《次元暴走：梗王肉鸽》下一阶段补缺与升级执行清单（Stage 8）

> 本文档面向本地开发代理 **Antigravity** 编写。请严格遵守 `GEMINI.md` 工程红线：Godot **4.7.2-stable (Forward+)**、严格静态类型检查（`untyped_declaration=2`，`unsafe_*=1`）、零裸 `print()`（统一使用 `Log.info/warn/error`）、所有伤害结算必须走 `DamagePipeline`、所有时间控制必须走 `TimeManager`。

---

## 目标总览

基于 `main` 当前最新状态（`3adaea32`），本阶段聚焦 **5 项高体感收益补缺**（不恢复此前已明确移除的 `W02_EVO`、`W04_EVO` 及 `S07–S09`）：

1. **音频补全与分场景 BGM**：扩展 `tools/generate_audio_assets.py` 生成 Boss 战专属 BGM、第三关雨林 BGM 与 `S11–S18` 新绝技专属音效，并在 `AudioManager` 与对应绝技中接入。
2. **`W03` 物理超度木鱼超进化（`W03_EVO`）**：新增 `W03 + R03 赛博佛珠` 超进化形态【赛博功德钟 · 物理大超度】，补齐中后期构筑质变深度。
3. **新热梗精英怪：高雅企鹅（`EnemyElitePenguin`）**：打破三关只有「KPI 监工」单一精英怪的局面，新增高辨识度伞剑突刺 + 伞盾格挡机制的「高雅企鹅」精英怪，并支持透明立绘零代码热加载。
4. **早期遗物卡面补缺与冗余清理**：清理 `assets/art/cards/素材1.png`–`素材3.png` 临时残留文件，并为缺少外置卡面的 `R02 / R03 / R04 / R07 / R08` 优化或生成高辨识度卡面。
5. **工程小问题修复与全量自动化测试验收**：修正 `greybox_arena.gd` 中 `J` 键旧日志文案，补齐本阶段自动化测试场景并跑通全仓全部无头测试。

---

## 任务 1：音频资产补全与 `AudioManager` 升级

### 1.1 扩展 `tools/generate_audio_assets.py` 并运行生成
使用 Python 3 标准库（零第三方依赖）新增以下 WAV 资产（44.1kHz 16-bit 单声道，无缝循环 / 防爆音归一化）：
- **BGM（`assets/audio/bgm/`）**：
  - `bgm_boss_battle.wav`：高速紧迫的赛博 Boss 战循环曲（145–152 BPM，带强低音脉冲与主旋律，无缝循环），匹配 `AudioManager.BOSS_BGM_CANDIDATES` 中已预留的文件名。
  - `bgm_stage3_rainforest.wav`：热带雨林节奏循环曲（马林巴琴/部落打击感 + 轻快合成器律动），用于第三关《奶龙雨林广场》。
- **新梗绝技专属 SFX（`assets/audio/sfx/`）**：
  - `sfx_skill_taunt_pull.wav`（`S11` 你过来啊：拉扯吸力 + 低频震波）
  - `sfx_skill_love_shield.wav`（`S12` 爱你老己：温暖和弦护盾展开）
  - `sfx_skill_time_stop.wav`（`S13` 时间差不多咯：金属怀表滴答 + 低沉时停减速音效）
  - `sfx_skill_escape_smoke.wav`（`S14` 跑路了兄弟：烟雾弹爆破 + 急促加速呼啸）
  - `sfx_skill_body_split.wav`（`S15` 会赢的：干脆利落的次元斩断声）
  - `sfx_skill_frost_domain.wav`（`S16` 凛冬将至：清脆冰晶凝结与寒风）
  - `sfx_skill_daipai_stomp.wav`（`S17` 带派不老铁：高空呼啸 + 沉重踏地震地）
  - `sfx_skill_stamp_erase.wav`（`S18` 查无此人：厚重公章盖印 + 档案注销清脆电子音）

### 1.2 升级 `scripts/autoload/audio_manager.gd`
- 新增 `play_stage_bgm(stage_id: int)` 方法：
  - 当 `stage_id == RunConfig.StageId.STAGE3_NAILONG_ARENA` 且存在 `bgm_stage3_rainforest.wav`（或 `.ogg`）时播放雨林 BGM；
  - 其余关卡沿用 `BGM_CANDIDATES`；
  - 保持 Boss 战切入 `BOSS_BGM_CANDIDATES`（现已命中 `bgm_boss_battle.wav`）并在退出 Boss 战或重开单局时恢复对应关卡 BGM。
- 在 `greybox_arena.gd` 进场/重置时调用 `AudioManager.play_stage_bgm(RunConfig.selected_stage)`。
- 在 `S11–S18` 触发点（`weapon_controller.gd` / 各 `vfx_skill_*.gd`）接入对应 `AudioManager.play_sfx(&"sfx_skill_...")`，注意使用节流参数防同帧爆音。

---

## 任务 2：`W03` 物理超度木鱼超进化（`W03_EVO`）

### 2.1 新增资源与配置
- 新建 `data/weapons/res_wpn_w03_evo.tres`：
  - `id = &"W03_EVO"`
  - `archetype` 与 `W03` 一致（木鱼光环类）
  - `display_name = "赛博功德钟 · 物理大超度"`
  - `tags = Array[StringName]([&"summon", &"meme", &"sustain"])`
  - 数值与机制：更大范围双波段金青功德震荡波（基础范围 `+35%`、冷却更快），每第 3 次敲击触发「功德圆满大钟震」——大范围高额伤害 + 强击退 + 清除范围内敌方普通弹幕，并按命中敌人数为玩家回复少量生命（带单次触发上限防数值失控）。
- 更新 `data/weapons/res_wpn_w03_muyu.tres`：
  - 绑定 `evolution_key_relic_id = &"R03"`（赛博佛珠）与 `evolved_weapon_data = preload("res://data/weapons/res_wpn_w03_evo.tres")`（使用 `.tres` 内标准 `ExtResource` 引用）。
- 在 `scripts/combat/weapon_controller.gd`、`scripts/combat/level_up_manager.gd`、`scripts/ui/codex_screen.gd` 中注册 `W03_EVO` 常量、攻击分支与图鉴条目。
- 在 `assets/art/cards/` 中生成或补充 `W03_EVO.png` 卡面（如暂无外置图则确保 `PlaceholderArt` 为 `W03_EVO` 绘制金青赛博古钟高辨识度程序化卡面）。

---

## 任务 3：新增热梗精英怪「高雅企鹅」（`EnemyElitePenguin`）

### 3.1 敌人数据与实体脚本
- 新建 `data/enemies/res_enemy_elite_penguin.tres`（`EnemyData`）：
  - `id = &"elite_penguin"`，`display_name = "高雅企鹅 · 视察官"`，`is_elite = true`
  - 偏高移速与中等精英血量，掉落赛博宝箱与高额经验。
- 新建 `scripts/enemies/enemy_elite_penguin.gd`（继承 `EnemyBase`）及对应场景 `scenes/enemies/enemy_elite_penguin.tscn`：
  - **视觉外观**：支持优先热加载 `res://assets/art/spr_elite_penguin.png`（透明 Q 版立绘，玩家后续可直接放入）；文件不存在时使用清晰可辨的程序化绘制（黑白圆企鹅 + 黑礼帽 + 墨镜反光 + 领带 + 黑色雨伞细剑）。
  - **核心战斗机制（2 套动作循环，清晰预警不偷袭）**：
    1. **高雅伞剑突刺**：地面出现 0.65s 细长品红警戒线，随后沿直线高速突刺并留下残影。
    2. **开伞格挡 + 优雅散射**：短暂撑开黑伞举盾（1.2s 内正面减伤 `50%`，头顶浮现「优雅」字样/特效），结束时向外发射 6 枚慢速扇形音符/绅士弹幕（适合玩家练习极限擦弹）。

### 3.2 接入刷怪导演与图鉴
- 在 `scripts/combat/wave_director.gd` 中接入 `EnemyElitePenguin`：
  - 第一关仍以「KPI 监工」为主，第二关与第三关（及无尽模式）在精英波次中轮换刷新「KPI 监工」与「高雅企鹅」，提升三张图的精英差异化。
- 在 `scripts/ui/codex_screen.gd` 与 `SaveData` 击杀统计中注册 `elite_penguin`，确保击杀后图鉴正确解锁与计数。

---

## 任务 4：早期遗物卡面补缺、临时文件清理与工程细节修复

1. **清理临时残留素材**：检查 `assets/art/cards/素材1.png`、`素材2.png`、`素材3.png` 是否仍被代码引用；若未被引用，从仓库中删除以保持目录整洁。
2. **补齐 5 张早期遗物卡面**：检查 `R02`、`R03`、`R04`、`R07`、`R08` 在 `PlaceholderArt` 中的渲染表现，在 `scripts/core/placeholder_art.gd` 或生成高清 PNG（`512×268`）补全其卡面辨识度，保证 4 选 1 票据卡与图鉴无简陋白框。
3. **修复旧调试日志**：将 `scripts/main/greybox_arena.gd` 中 `KEY_J` 触发时的日志文案从 `"快捷体验：已解锁并齐发 S07–S10 四大炫酷新绝技！"` 修正为 `"快捷体验：已解锁并齐发 S10–S18 特色绝技与 R19 咧嘴暴击猫！"`。

---

## 任务 5：自动化测试与验收标准

1. 新建 `tests/test_stage8_next_polish.gd` 与 `tests/test_stage8_next_polish.tscn`，覆盖：
   - 新增 WAV 音频文件存在且 `AudioManager.play_stage_bgm()` / 新 SFX 调用零报错；
   - `W03` 满级 + `R03` 正确刷出 `W03_EVO` 超进化卡，进化后攻击逻辑、清弹与回血上限正常；
   - `EnemyElitePenguin` 可正常生成、执行突刺预警/开伞格挡状态机，击杀后正确触发精英宝箱与图鉴计数。
2. 在无头模式下运行**全仓全部自动化测试（共 23 套 `tests/*.tscn`）**，必须全部退出码为 `0` 且无 GDScript 静态类型警告/错误。
3. 完成后更新 `README.md` 中的测试数量、武器超进化说明与精英怪列表，并按清晰语义化 commit 提交推送至 `main`。
