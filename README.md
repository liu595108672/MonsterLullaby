# 怪物安眠曲 · Monster Lullaby

> 温柔地送怪物们集体长眠。

水彩绘本风的割草肉鸽（Vampire Survivors 类）。用 **Godot 4.7** 制作：自动攻击、升级三选一、三条永久养成线。全部界面由代码构建，美术为 AI 生成的水彩贴图，音效与 BGM 为程序合成。

| | |
|---|---|
| 主菜单 | ![主菜单](shots/oss_main.png) |
| ![备战](shots/oss_prep.png) | ![战斗](shots/oss_game.png) |
| ![升级三选一](shots/oss_levelup.png) | ![星盘](shots/oss_tree.png) |

---

## 玩法特点

- **5 名骑士**，各自绑定一把起手武器与一个专属被动：铁皮骑士（重甲近战）、灰烬法师（脆皮爆发）、游荡游侠（迅捷暴击）、提灯修女（护体站桩 · 灯火不灭）、紫电妖姬（聚怪炸群 · 雷音递进）。五位角色全部直接可选，修女与妖姬进场时还各有自己的开场词。
- **职业专属局内技能**：升级三选一里，每个职业还有**五条**只属于自己的技能线（各 3 级）——骑士：不屈怒火（受击反击冲击）/钢铁之躯/金身（周期无敌）/重踏（践踏+减速）/血牛；法师：余烬共鸣（击杀留火池）/灰烬催化/连锁火花（光弹弹射）/急速咒咏/脆弱咒契（高伤低血）；游侠：弱点洞察（洞穿标记）/风之行者/翻滚闪避（周期位移+无敌）/拾荒/风声猎猎；修女：圣愈之盾（光盾回血）/不灭灯焰/烛照（周期圣光冲击）/福音/静谧；妖姬：电磁过载（雷链 3+ 目标炸冲击）/高压电流/雷云落雷（敌群最密处落雷）/静电场（贴身麻痹）/急拍。同一张图，五个职业走出五条完全不同的构筑。
- **16 种武器**（各 5 级，最多带 6 把）：长剑挥砍、圣光弹、环绕圣盾、烈焰新星、回旋匕首、雷霆锁链、圣水领域，加上 **旋风斩**（原地旋身双弧刀轮）、**荆棘长鞭**（直线抽飞）、**箭雨**（扇形撒箭）、**奥术回环**（环形弹幕）、**陨星术**（预警落点 + 天降陨石，3 级起留火）、**圣光射线**（贯穿光束，3 级起双发）、**爆裂火球**（抛物线落地爆炸 + 火池）、**冰霜冲击**（寒气环减速）、**幽魂灯**（绕身灯魂自动吐光弹）。
- **命中触发的被动**：引燃（点燃持续掉血）/ 霜寒（减速）/ 噬血（回血）/ 回响（弹出灵弹）——任何武器的直接命中都可能触发，堆等级提高概率与强度。
- **主动技能（11 选 2）**：保命向——圣盾（3 秒无敌）/ 圣疗（回复 45% 生命）/ 疾风步（瞬移 240px + 短无敌）/ 时之禁锢（全场减速 70% 持续 5 秒）；进攻向——震退新星（360 范围伤害击退）/ 天罚（480 范围高伤审判）/ **狂化**（6 秒攻速翻倍、伤害 +30%、移速 +15%）/ **雷暴**（4 秒 8 道落雷追着怪堆劈）；清场向——**湮灭领域**（380 范围 400 固定伤害清空杂兵）/ **破军光炮**（朝面朝方向轰出 620 长贯穿光炮，直线上 320 固定伤害）/ **处决**（190 范围内敌人立即死亡，精英照杀、BOSS 除外）。备战页选 2 个带入本局，Q / E 释放，每局次数有限、用完即止；释放时有槽位闪光、全屏技能色边缘闪光、施法起手式与技能名飘字。
- **撑 5 分钟，击杀 BOSS 即通关**。每 60 秒左右出精英，第 5 分钟 BOSS 从地里爬出来，**半血进入狂怒的二阶段**（提速、召唤加密）。
- **无尽模式**：波次生存挑战。每 20 秒推进 1 波，1–10 波腐旧地牢 → 11–20 波荒芜墓园 → 21–30 波熔火深渊，30 波后进入下一轮循环；每座地牢第 5 波出 2 只精英、第 10 波出 3 只精英 + BOSS（击破不结束对局）。敌人的血量、移速、每波数量与同屏上限随波次持续攀升，直到把你淹没；倒下或撤退即按**生存时间**录入主菜单的「无尽榜单」（前 10 名，调试模式不计入），魂晶照常结算。
- **三条局外养成线**（圣坛，互不干扰）：
  - **圣坛强化**：8 项纯数值永久升级；
  - **遗物**：8 件买断制，随身携带（可解锁第 2 格），效果偏"改规则"；
  - **星盘**：圣光 / 烈焰 / 亡魂三派各一张 20 节点星盘，点亮即永久生效，但必须先点亮父节点——既是成长线，也是一张要一步步铺开的路线图。
- **3 张地图**：腐旧地牢（新手）→ 荒芜墓园（中等）→ 熔火深渊（困难），各自专属地面、色调与刷怪池，BOSS 各就各位。

存档在 `user://save_data.json`。暂停菜单（ESC）里可以调音效/音乐音量和屏幕震动开关。

## 下载与构建

[Releases](https://github.com/liu595108672/MonsterLullaby/releases) 提供 Windows / Linux / macOS / Web 四平台包，推 tag 自动打包（macOS 包未签名，首次打开需右键 → 打开）。

**网页版在线试玩**：<https://monsterlullaby.xyz>（国内直连推荐入口）或 <https://liu595108672.github.io/MonsterLullaby/>（海外备用；两者内容同步，每次推送到 main / tag 由 `pages.yml` 自动部署到 GitHub Pages + Cloudflare）。桌面浏览器 + 键鼠；手机浏览器横屏触屏可玩：按住屏幕拖动 = 移动，右下按钮 = 主动技，右上 II = 暂停，首次触摸会尝试全屏并锁横屏；首次加载约 65 MB（`monsterlullaby.xyz` 托管于 Cloudflare Worker + R2，部署脚本 `tools/cf_deploy.sh`）

自己构建：用 Godot 打开项目 → 项目 → 导出（四平台预设已配好），或命令行：

```bash
godot --headless --path . --export-release "Windows" build/windows/MonsterLullaby.exe
godot --headless --path . --export-release "Web" build/web/index.html   # 无线程版，静态托管即可跑
```

## 快速开始

1. 安装 [Godot 4.7](https://godotengine.org/download)（标准版即可，本项目用 GL Compatibility 渲染）。
2. 克隆本仓库，用 Godot 打开 `project.godot`，按 F5 运行。

命令行直跑：

```bash
Godot --path <项目目录>
```

首次在新机器上打开若贴图/字体未导入，先执行一次：

```bash
Godot --headless --path <项目目录> --import
```

窗口 1280×720，可在 `project.godot` 里改 `window/size`。

## 操作

| 按键 | 说明 |
| --- | --- |
| WASD / 方向键 | 移动，武器全自动开火 |
| Q / E（备用 J / K） | 释放槽位 1 / 2 的主动技能（次数有限） |
| 1 / 2 / 3 或鼠标点击 | 升级时三选一 |
| ESC | 暂停（继续 / 音效 / 音乐 / 放弃本局） |
| 鼠标 | 选角色、选地图、买圣坛强化、点结束按钮 |

## 目录结构

```
├─ project.godot
├─ scenes/            # 只有根节点 + 脚本，UI 全部代码构建
├─ scripts/
│  ├─ autoload/       # GameData（存档/元进度）、Sfx（音效池+BGM）
│  ├─ data/content.gd # 全部数值表（武器/敌人/地图/圣坛/遗物/星盘）
│  ├─ data/skeleton_rigs.gd # 五职业骨骼与切块数据（原图像素坐标）
│  ├─ game/           # world、player、enemy、weapon、projectile、pickup、fx_*
│  ├─ ui/             # theme、hud、levelup、pause_overlay、star_chart
│  └─ screens/        # 主菜单、备战、圣坛、结算
├─ assets/
│  ├─ sprites/        # 水彩贴图（含 anim/ 序列帧与 raw/ 源图）
│  ├─ audio/          # 15 个程序合成音效 + 循环 BGM
│  ├─ fonts/          # 思源黑体子集（见下方素材说明）
│  └─ shaders/        # 暗角
├─ tools/             # 贴图裁剪、序列帧打包、地面平铺、音频合成、字体子集、自动截图、骨骼切块与验收、武器特效实拍台
└─ shots/             # 各界面验收截图
```

调平衡只改一个文件：`scripts/data/content.gd`——`RUN_TIME`、`HEROES`、`WEAPONS`、`PASSIVES`、`ENEMIES`、`MAPS`、`META`、`RELICS`、`TREE` 全在里面。

## 开发 / 调试工具

**免手动跑图**（AI 自动绕圈打怪 + 免伤 + 每 10 秒打印 `[SIM]` 状态）：

```bash
Godot --path <项目目录> res://scenes/game.tscn --autoplay --godmode
```

**自动截图**（输出到 `shots/`）：

```bash
Godot --path . res://tools/shot.tscn --screen=main_menu
Godot --path . res://tools/shot.tscn --screen=prep
Godot --path . res://tools/shot.tscn --screen=altar --tab=relic --grant=1
Godot --path . res://tools/shot.tscn --screen=altar --tab=tree --treepath=flame --grant=1
Godot --path . res://tools/shot.tscn --screen=game --wait=90 --autoplay --godmode
Godot --path . res://tools/shot.tscn --screen=game --mode=levelup
Godot --path . res://tools/shot.tscn --screen=game --mode=boss --wait=12
```

常用参数：`--grant=1` 内存里全解锁（不写存档）、`--gold=数量`、`--tab=meta|relic|tree`、`--treepath=holy|flame|soul`、`--hero=xx --map=xx`、`--out=文件名`、`--after=秒`、`--timescale=2` 加速时间、`--autoplay` 自动选卡打怪。

**骨骼纸偶**（五职业都是 Skeleton2D + Polygon2D）：

```bash
Godot --path . res://tools/rig_bench.tscn            # 验收条：原画 / 静止 / 待机 / 走路四相位 / 蓄力 / 出手 / 受击
                                                     #   + 未覆盖像素诊断 → shots/rig_bench_<key>.png、rig_cover_<key>.png
Godot --path . res://tools/rig_motion.tscn --keys=mage --mode=walk --view=lower --zoom=3 --slow=2
                                                     # 逐帧帧条（看走路 / 攻击细节）→ /tmp/rig_motion/sheet_<key>_<mode>.png
Godot --headless --path . -s tools/rig_cut.gd        # 改了 tools/rig_regions.gd 后重新烘焙切块（全量重写）
```

`rig_bench` 加 `--keys=mage,ranger` 只看指定角色；`rig_motion` 的 `--mode=attack --kind=boomerang --at=0.2` 看指定武器的出手动作，`--view=full|upper|lower|legs` 取景，`--slow=3` 放慢三倍、`--every=2` 隔帧抽。

**武器 / 特效实拍台**（加载真实战斗、强制装备、逐帧连拍成帧条）：

```bash
Godot --path . res://tools/fx_bench.tscn --autoplay --godmode --nolevelup --hero=mage \
      --weapons=meteor,fireball --wlv=3 --stand --wait=6 --frames=24 --gap=0.06 --speed=1 --crop=230 --zoom=1 --cols=6
# → /tmp/fx_bench/sheet_<hero>_<武器>_lv<N>.png
```

常用参数：`--weapons=a,b` 强制装备（缺省用该职业起手武器）、`--wlv=N` 装备等级、`--passives=ignite,frost` 开局点亮被动、`--stand` 原地不动让怪围上来、`--useactive=storm|rage|...` 开拍瞬间放主动技能、`--lvfx` 放升级特效、`--tag=名字` 自定义输出名。`--carddump` 只打印全部武器的升级卡面文案然后退出。

**模拟测试参数**（`game.tscn`）：`--autoplay --godmode --hero=xx --speed=N --simsec=秒`，另有 `--weapons=a,b --wlv=N --passives=a,b --nolevelup --stand --cap=N` 强制一套装备 / 临时改普通敌人上限跑模拟（验收 / 平衡采样用）。无尽模式加 `--endless`，`--startwave=N` 直接从第 N 波开打（立刻触发该波事件），`--simquit` 在结算瞬间退出进程（配合 `--simsec` 量整局）。

**调试模式**：主菜单右下角有「调试模式」开关，一键把魂晶（999999）、圣坛强化全满级、遗物全买断（双格）、三派星盘全点亮、角色全解锁——验证各种强化之后的手感用。开启时原存档会先备份到 `save_debug_backup.json`，关掉开关即原样恢复（调试期间的通关 / 魂晶都不会留下）。截图工具也可以用 `--debug=1` / `--debug=0` 开关。

**资源重建**：

```bash
Godot --headless --path . --import              # 重新导入
Godot --headless --path . -s tools/trim_sprites.gd   # 裁贴图透明边
Godot --headless --path . -s tools/pack_frames.gd    # 序列帧打包（raw/ → anim/）
Godot --headless --path . -s tools/make_tiles.gd     # 地面无缝平铺
python3 tools/gen_audio.py                           # 重新合成音效与 BGM
```

## 实现要点（想参与开发先看这里）

- **敌人不自治**：`Enemy` 没有 `_physics_process`，由 `GameWorld` 统一 tick；邻近查询走 80px 网格空间哈希，分离推挤同处完成，普通怪上百同屏不掉帧。
- **武器只有一个类**：`Weapon` 按 `kind` 分派 `melee_arc / projectile / orbit / nova / boomerang / chain / zone`，加新武器 = 在 `content.gd` 加一条数据 + 需要时补一个 `kind`。
- **星盘运行时是参数表**：三派各有 `_holy_params() / _flame_params() / _soul_params()` 把节点折算成一组数值，几何函数只读参数——加节点不碰战斗代码。
- **两套复用机制**：① `damage_enemy()` 检查敌人身上的 `mark_until` 印记，3 秒内受伤 +15%；② `projectile.gd` 支持 `on_hit` 回调，亡魂派节点大多挂在这上面。
- **加成统一入口**：`GameData.meta_bonus()` 把圣坛等级 + 携带遗物 + 已点亮节点按 key 相加，`Player.recalc()` 一次性换算。
- **难度曲线**在 `world.gd` 的 `_update_difficulty()`：血量按实际分钟推进（5 分钟一局的前 5 分钟与旧 8 分钟版一致，终盘 2.62×）；速度与刷怪间隔随对局进度推进、到 BOSS 时到顶。**普通敌人同屏上限 `MAX_ENEMIES` = 150**（到顶后不再刷新普通怪；精英与 BOSS 不占名额也不受上限限制，全图只数普通怪）。
- **纸片人动画**（敌人，以及没有骨骼切块数据的角色兜底）：`pose_sprite.gd` 序列帧管手脚摆放（2 帧走路 + 待机 + 出手，预留 `_wind` 蓄力帧），程序化管"灵动"的部分：步频随实际速度缩放、迈步晃肩、朝移动方向前倾、转向先压扁再翻面、随机相位呼吸待机、出手蓄力下压与过冲跳步、受击挤压回弹、死亡倒地——只改 transform 不加节点。
- **骨骼纸偶**：`skeleton_actor.gd`（Skeleton2D + Bone2D + Polygon2D，搭骨架 + 姿态原语）+ `skeleton_motion.gd`（五职业各自的待机 / 走路 / 攻击 / 受击姿态）——把一张待机原画切成若干多边形块（`scripts/data/skeleton_rigs.gd`，原图像素坐标），每块 100% 权重刚体绑到一根骨头上，程序化驱动骨骼。**五名英雄全部使用**：骑士挥剑、妖姬蹦跳、法师袍摆 + 托焰施法、游侠双段腿 + 侧抛匕首、修女小碎步 + 举灯（光盾命中时灯笼还会轻提一下）。接口与 `PoseSprite` 完全一致，`Player._build_sprite()` 按 sprite key 自动选用。切块数据骑士 / 妖姬为手写，法师 / 游侠 / 修女由 `tools/rig_regions.gd`（骨骼位置 + 每个部件的粗区域、层级、排除关系）经 `tools/rig_cut.gd` 烘焙：粗区域 ∩ 不透明像素 → 精确多边形 + 垫底块 + 三角化自检。自检工具：`rig_bench.tscn`（验收条 + 未覆盖像素诊断）、`rig_motion.tscn`（逐帧帧条）。
- **武器全是"数据 + 一个 kind"**：`Weapon` 按 `kind` 分派 16 种开火方式（`melee_arc / projectile / orbit / nova / boomerang / chain / zone / spin / whip / fan / ring / strike / beam / lob / frost / summon`），加新武器 = `content.gd` 加一条 + 需要时补一个 `kind`；卡面的数值项按 `stat_text` 自动生成（`world._fmt_stat` 决定整数 / 百分比 / 秒 / 小数）。
- **打击反馈**：`world.damage_enemy()` 是唯一入口——命中溅方向性碎屑（`fx_shards`）、暴击出四角星芒（`fx_ring.star`）、死亡有尘环 + 魂光（`fx_soul`）+ 碎屑、升级有光柱 + 金环（`fx_levelup`）；每件武器自带专属特效（`fx_spin / fx_whip / fx_lance / fx_strike / fx_lob / fx_wisp / fx_nova` 等，全部 `_draw` 程序绘制）。**全部特效走加法混合**（`GameContent.fx_material()`，光叠光烧成白热），粒子用 CPUParticles2D；碎屑/文字有每 0.1 秒的预算（`shard_budget / text_budget`），群怪不炸。精英与 BOSS 登场自带三重贴地冲击环 + 爆闪的出场秀。
- **状态与被动**：`world._roll_procs()` 在每次直接命中后按概率判引燃 / 霜寒 / 噬血 / 回响；持续伤害（火池跳伤、点燃跳伤）走 `damage_enemy(proc=false)` 不重复触发被动。敌人身上的火舌 / 冰棱由子节点 `FXStatus` 盖在纸偶之上绘制；玩家「狂化」在 `player.recalc()` 里读 `rage_t` 折算。
- **远敌回收**：离玩家 980px 以上的怪传回视野外一圈重新进场（`_recycle_far`），被甩在身后的怪不再占同屏上限。
- **游戏时钟**：印记（`mark_until`）与延时事件（`defer_game`）都挂在 `elapsed` 上——升级暂停期间不流逝，打击停顿也不会拖慢它们。
- **BOSS 二阶段**：半血自动狂怒（`enemy.gd` `_enter_phase2`）：移速 +25%、冲撞更狠更频、召唤间隔 9s → 5s 且一次 7 只。
- **星盘运行时独立成类**：`star_tree.gd` 只做「已点亮节点 → 参数表 → 定时触发」，`world.gd` 只保留遗物计时与一行转发——加第 4 派星盘不碰战斗主循环。

## Roadmap

- [x] BOSS 第二阶段（半血狂怒：提速、循环节奏缩短、召唤加密）
- [x] 后期同屏密度优化（远敌回收：甩在身后的怪传回视野外圈）
- [x] 修女 / 妖姬上线后的平衡数据验收（autoplay 曲线对比基线）
- [x] 导出配置与 GitHub Releases 自动打包（Windows / macOS / Linux / Web）
- [x] 音量滑条、屏幕震动开关等设置项
- [x] 新角色（修女 / 妖姬）与战斗内台词气泡
- [x] 铁皮骑士 / 紫电妖姬 的 Skeleton2D + Polygon2D 骨骼纸偶（切块数据 + 程序化骨骼动画）
- [x] 其余三职业（灰烬法师 / 游荡游侠 / 提灯修女）骨骼化：半自动切块管线 + 各自的走路 / 攻击动作
- [x] 主动保命技能（6 选 2，Q / E 释放，每局次数有限 → 8 选 2：新增狂化、雷暴）
- [x] 武器扩充到 16 种（旋风斩 / 荆棘长鞭 / 箭雨 / 奥术回环 / 陨星术 / 圣光射线 / 爆裂火球 / 冰霜冲击 / 幽魂灯）+ 命中触发被动（引燃 / 霜寒 / 噬血 / 回响）+ 全套打击反馈特效
- [x] 无尽模式（三地牢轮转波次生存 + 主菜单无尽榜单）
- [x] 移动端触屏：手机浏览器横屏游玩（浮动虚拟摇杆 + 触屏技能/暂停按钮 + 高分屏渲染降载）
- [ ] 手柄支持

## 素材与致谢

- **美术**：AI 生成的水彩绘本风贴图，经 `tools/trim_sprites.gd`、`tools/pack_frames.gd` 裁切打包。
- **音频**：`tools/gen_audio.py` 程序合成（音效 + BGM），无第三方采样。
- **字体**：[思源黑体 Source Han Sans CN Bold](https://github.com/adobe-fonts/source-han-sans) 子集（仅打包游戏文本用到的字符），按 [SIL Open Font License 1.1](assets/fonts/OFL.txt) 分发。
- **引擎**：[Godot Engine](https://godotengine.org) 4.7。

## License

代码与游戏资源以 [Apache-2.0](LICENSE) 发布；`assets/fonts/` 下的思源黑体子集按 [SIL OFL 1.1](assets/fonts/OFL.txt) 单独分发。
