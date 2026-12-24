# MeatGame 美术素材来源与规范记录（Asset Sources & Provenance）

本文档记录 `assets/art/` 与 `assets/art/cards/` 在视觉大升级（Stage 13）中新增、重制及压缩规范化的全部贴图资产来源、生成工艺、尺寸规格与授权说明。

## 1. 统一技术规格与视觉风格
- **画风定位**：高对比赛博动漫赛璐璐风 + 搞笑热梗气质（参考《绝区零 (ZZZ)》/《女神异闻录 5 (P5)》/《Hades》及 OpenGameArt / Kenney CC0 赛博俯视角色彩与轮廓规范）。
- **抠图与边缘规范**：全部透明 PNG 经由 [`tools/process_visual_overhaul_assets.py`](../../tools/process_visual_overhaul_assets.py) 边界洪泛去背 + 边缘色度去污（Edge Decontamination）处理，零白边、零地面假阴影、完整 RGBA 透明通道。
- **体积约束**：全部角色/Boss/怪物精灵严格控制在 `< 350 KB`（卡面 `jufufu.png < 280 KB`），无 `> 1 MB` 未压缩大文件。

## 2. 主角四态高清立绘（`512×512` RGBA）
| 文件名 | 角色 / 形态 | 来源与工艺 | 许可 |
|---|---|---|---|
| `spr_char_ju_fufu*.png`（4 态） | 橘福福（待机/奔跑/冲刺/大招） | 项目既有原始定制 Q 版赛璐璐立绘（基准风格标杆） | 项目原创 |
| `spr_char_lin_jiaban.png` / `_run` / `_dash` / `_ult` | 林加班（赛博社畜剑客 4 态） | 项目原创赛璐璐角色原画 + 姿态/斩击光效合成与去背规范化 | 项目原创 |
| `spr_char_juan_aqiang.png` / `_run` / `_dash` / `_ult` | 卷王阿强（超频双持枪手 4 态） | 项目原创双版赛璐璐原画 + 弹幕/雷电特效合成与去背规范化 | 项目原创 |
| `spr_char_cyber_monk.png` / `_run` / `_dash` / `_ult` | 赛博禅师（电子木鱼潮僧 4 态） | 项目原创双版赛璐璐原画 + 金色赛博莲华法阵合成与去背规范化 | 项目原创 |

## 3. 普通怪与精英怪高清贴图（`256×256` / `320×320` RGBA）
彻底替代原有 100% 程序几何占位符，全部接入热加载路径：

| 文件名 | 敌人名称 | 尺寸 | 来源与工艺 | 许可 |
|---|---|---|---|---|
| `spr_enemy_keyboard_warrior.png` | 暴走键盘侠 | `256×256` | 项目原创 RGB 键帽装甲怪原画 + 去背水平校准（默认朝右） | 项目原创 |
| `spr_enemy_slime.png` | 摸鱼史莱姆 | `256×256` | 项目原创多层矢量 SVG（ThorVG `1024×1024` 超采样光栅化） | 项目原创 |
| `spr_enemy_popup_bomber.png` | 404 弹窗自爆怪 | `256×256` | 项目原创多层矢量 SVG（ThorVG `1024×1024` 超采样光栅化） | 项目原创 |
| `spr_enemy_danmaku_turret.png` | 弹幕炮台怪 | `256×256` | 项目原创多层矢量 SVG（ThorVG `1024×1024` 超采样光栅化） | 项目原创 |
| `spr_enemy_laser_drone.png` | 需求激光扫描仪 | `256×256` | 项目原创多层矢量 SVG（ThorVG `1024×1024` 超采样光栅化） | 项目原创 |
| `spr_enemy_ppt_spinner.png` | PPT 画饼师 | `256×256` | 项目原创多层矢量 SVG（ThorVG `1024×1024` 超采样光栅化） | 项目原创 |
| `spr_enemy_vortex_leech.png` | 内卷漩涡怪 | `256×256` | 项目原创多层矢量 SVG（ThorVG `1024×1024` 超采样光栅化） | 项目原创 |
| `spr_enemy_elite_kpi.png` | KPI 监工精英 | `320×320` | 项目原创多层矢量 SVG（ThorVG `1024×1024` 超采样光栅化） | 项目原创 |
| `spr_enemy_elite_penguin.png` | 高雅企鹅精英 | `320×320` | 项目原创多层矢量 SVG（ThorVG `1024×1024` 超采样光栅化） | 项目原创 |

## 4. 三大终局 Boss 双形态高清贴图（`512×512` RGBA）
| 文件名 | Boss / 形态 | 来源与工艺 | 许可 |
|---|---|---|---|
| `spr_boss_nailong_idle.png` | 暴走奶龙（常态） | 高清重制赛璐璐热梗立绘（替代原 256×256 糊图，配赛博王冠与领带） | 项目原创 |
| `spr_boss_nailong_attack.png` | 暴走奶龙（狂笑攻击态） | 512×512 赛璐璐双边平滑重构 + 粗墨线描边 + 赛博王冠/飞舞领带/狂笑电弧 | 项目原创 |
| `spr_enemy_boss_ai_core.png` | AI 降本增效核心（常态） | 项目原创赛博棱镜主机与四翼浮游炮原画 + 零白边抠图 | 项目原创 |
| `spr_enemy_boss_ai_core_attack.png` | AI 降本增效核心（超频暴走态） | 基于常态主图进行猩红品红等离子超频色域重构 + 十字瞄准激光星芒 | 项目原创 |
| `spr_enemy_boss_nian.png` | 年兽机甲（常态） | 项目既有 512×512 定制赛博年兽立绘 | 项目原创 |
| `spr_enemy_boss_nian_attack.png` | 年兽机甲（喷火狂暴二态） | 项目原创喷火双炮过载年兽原画 + 零白边抠图 | 项目原创 |

## 5. 卡牌与参考素材规范化
- `assets/art/cards/jufufu.png`：由 `2048×2048 (7.1 MB)` 规范重采样与无损透明通道压缩至 `512×512 (< 280 KB)`。
- `assets/art/cards/S03_death_defy.png`、`assets/art/cards/S04_hupowang.png`：规范智能裁切为标准卡面尺寸 `512×268 (< 350 KB)`。
- **公共领域/开源构图与风格参考**：
  - OpenGameArt.org（CC0 2D 俯视角科幻/赛博角色轮廓与弹幕明度对比规范：`https://opengameart.org/`）
  - Kenney Assets Library（CC0 1.0 Public Domain Sci-Fi / Monster 轮廓比例参考：`https://kenney.nl/assets`）
