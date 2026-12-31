class_name GameContent
extends RefCounted

## 全局数值与内容表。所有平衡性参数集中在这里，调手感只改这个文件。

const RUN_TIME := 300.0      # 一局时长（秒），到点刷 Boss，击杀 Boss 通关
const WEAPON_SLOTS := 6      # 最多携带武器数
const COIN_REWARD_MULT := 2.0  # 魂晶拾取收益倍率（v0.14.1：单局奖励翻倍）

# ---------------------------------------------------------------- 无尽模式
# 每 ENDLESS_WAVE_TIME 秒推进一波，每座地牢 ENDLESS_STAGE_WAVES 波，三座地牢轮转循环。
# 波次事件：每座地牢第 5 波刷 2 只精英；第 10 波刷 3 只精英 + BOSS。
const ENDLESS_WAVE_TIME := 20.0
const ENDLESS_STAGE_WAVES := 10
const ENDLESS_STAGE_MAPS := ["dungeon", "grave", "abyss"]
# 增强模型（波次 w 从 1 开始，x = w - 1）：
#   血量倍率 = 1 + FLAT*x + POW*x^1.5 + STAGE_STEP*地牢序号（每 10 波 +18%，换场即变硬）
#   BOSS / 精英在无尽里按 BOSS_HP_MULT / ELITE_HP_MULT 打折：普通模式的 BOSS 是按 5 分钟终局
#   （lv22+）设计的，而无尽第 10 波（3 分钟）玩家还只有 lv14 左右，不打折根本打不动
#   移速倍率 = 1 + SPEED_STEP*x（封顶 +25%）
#   刷怪间隔 0.72 → INTERVAL_MIN 秒（RAMP_WAVES 波压满）；每波只数 2 → BATCH_MAX（每波 +BATCH_STEP）
#   普通怪同屏上限 120 → CAP_MAX（每波 +CAP_STEP；v0.20.2 性能取舍：150/220 压不满帧的设备吃不消）
const ENDLESS_HP_FLAT := 0.06
const ENDLESS_HP_POW := 0.0028
const ENDLESS_STAGE_STEP := 0.18
const ENDLESS_BOSS_HP_MULT := 0.55
const ENDLESS_ELITE_HP_MULT := 0.8
const ENDLESS_SPEED_STEP := 0.006
const ENDLESS_SPEED_CAP := 0.25
const ENDLESS_SPAWN_INTERVAL_MIN := 0.30
const ENDLESS_SPAWN_RAMP_WAVES := 45.0
const ENDLESS_BATCH_STEP := 0.24
const ENDLESS_BATCH_MAX := 10
const ENDLESS_CAP_BASE := 120
const ENDLESS_CAP_STEP := 1
const ENDLESS_CAP_MAX := 160

# ---------------------------------------------------------------- 角色
const HEROES := {
	"knight": {
		"name": "铁皮骑士",
		"tag": "重甲 · 近战",
		"desc": "被地牢吞下的第四十七位骑士。盔甲比他本人更能打，头盔里全是勇气和霉味。",
		"hp": 150, "speed": 190, "damage": 1.22, "armor": 0.18,
		"crit": 0.06, "start_weapon": "sword",
		"sprite": "knight", "color": Color("c8a24a"),
		"zh": "生命高、减伤强，前期最稳的莽夫。"
	},
	"mage": {
		"name": "灰烬法师",
		"tag": "脆皮 · 爆发",
		"desc": "为了寻找一页丢失的禁咒，把整座塔都烧了。他说那是意外，但听起来不太像。",
		"hp": 102, "speed": 202, "damage": 1.45, "armor": 0.0,
		"crit": 0.10, "start_weapon": "bolt",
		"sprite": "mage", "color": Color("7f9ec4"),
		"zh": "伤害加成最高，靠距离和范围滚雪球。"
	},
	"ranger": {
		"name": "游荡游侠",
		"tag": "迅捷 · 暴击",
		"desc": "在墓园里迷路三年，靠吃怪物口粮活了下来。现在跑得比乌鸦还快。",
		"hp": 116, "speed": 218, "damage": 1.22, "armor": 0.06,
		"crit": 0.22, "start_weapon": "dagger",
		"sprite": "ranger", "color": Color("8fae7a"),
		"zh": "移速与暴击出色，跑图捡经验最舒服。"
	},
	"sister": {
		"name": "提灯修女",
		"tag": "护体 · 站桩",
		"desc": "圣堂派她来给地牢的亡者做临终关怀。她到了才发现，这里没有一个打算临终，只好先关怀它们的头。",
		"hp": 136, "speed": 196, "damage": 1.25, "armor": 0.15,
		"crit": 0.06, "start_weapon": "orbit",
		"sprite": "sister", "color": Color("d8a45e"), "passive": "lamp",
		"open_line": "别怕，很快就结束了。",
		"low_line": "名字我记下了。",
		"zh": "光轮贴身转，站着不动也能磨——最省心的站桩流。"
	},
	"dancer": {
		"name": "紫电妖姬",
		"tag": "妩媚 · 炸群",
		"desc": "酒馆头牌，一支舞能让整条街安静下来。雨夜她吞下一颗本要替她赎身的雷髓珠——现在谁碰她谁麻，排队的人反倒更多了。",
		"hp": 100, "speed": 214, "damage": 1.38, "armor": 0.0,
		"crit": 0.24, "start_weapon": "chain",
		"sprite": "dancer", "color": Color("9d86cc"), "passive": "cadence",
		"chain_ramp": 0.12,
		"open_line": "铃响三声，你就该散了。",
		"combo_line": "这杯我请，手别伸过来。",
		"zh": "先把怪引成一堆，再落雷——跳数越多，伤害越狠。"
	},
}

# ---------------------------------------------------------------- 武器
# kind: melee_arc / projectile / orbit / nova / boomerang / chain / zone
#       spin 旋风斩 / whip 长鞭 / fan 扇形箭雨 / ring 环形弹幕 / strike 天降 / beam 贯穿射线 / lob 抛物线投掷 / frost 减速新星 / summon 召唤物
# stat_text：升级卡面显示的数值项（标签 → base/growth 里的 key），顺序即显示顺序
const WEAPONS := {
	"sword": {
		"name": "长剑挥砍", "kind": "melee_arc",
		"glyph": "剑", "color": Color("d9c6a0"), "icon": "",
		"desc": "朝面向方向挥出弧形刀气，近身清场。",
		"base": {"damage": 26.0, "cooldown": 0.95, "range": 140.0, "arc": 120.0, "knock": 150.0},
		"growth": {"damage": 7.0, "cooldown": -0.05, "range": 14.0, "arc": 6.0, "knock": 20.0},
		"stat_text": {"damage": "伤害", "range": "范围", "cooldown": "冷却"},
	},
	"bolt": {
		"name": "圣光弹", "kind": "projectile",
		"glyph": "光", "color": Color("e8d493"), "icon": "bolt",
		"desc": "自动锁定最近的敌人，射出追踪光弹。",
		"base": {"damage": 18.0, "cooldown": 1.05, "count": 2.0, "pierce": 0.0, "speed": 520.0, "life": 1.6},
		"growth": {"damage": 6.0, "cooldown": -0.06, "count": 0.5, "pierce": 0.3, "speed": 30.0},
		"stat_text": {"damage": "伤害", "count": "弹数", "pierce": "穿透"},
	},
	"orbit": {
		"name": "环绕圣盾", "kind": "orbit",
		"glyph": "盾", "color": Color("b9c8d8"), "icon": "shield",
		"desc": "召唤环绕自身的圣盾，触碰到的敌人持续受伤。",
		"base": {"damage": 13.0, "cooldown": 0.0, "count": 2.0, "radius": 82.0, "speed": 2.3, "hit_cd": 0.42},
		"growth": {"damage": 4.5, "count": 0.75, "radius": 7.0, "speed": 0.12},
		"stat_text": {"damage": "伤害", "count": "盾数", "radius": "半径"},
	},
	"nova": {
		"name": "烈焰新星", "kind": "nova",
		"glyph": "焰", "color": Color("d08055"), "icon": "",
		"desc": "以自身为中心炸开一圈火环，清空贴身怪群。",
		"base": {"damage": 26.0, "cooldown": 3.20, "radius": 155.0, "speed": 420.0},
		"growth": {"damage": 10.0, "cooldown": -0.22, "radius": 22.0, "speed": 20.0},
		"stat_text": {"damage": "伤害", "radius": "半径", "cooldown": "冷却"},
	},
	"dagger": {
		"name": "回旋匕首", "kind": "boomerang",
		"glyph": "匕", "color": Color("a8bbb0"), "icon": "dagger",
		"desc": "掷出会自动飞回的匕首，来去都割人。",
		"base": {"damage": 17.0, "cooldown": 1.75, "count": 1.0, "range": 230.0, "speed": 540.0},
		"growth": {"damage": 6.0, "cooldown": -0.11, "count": 0.5, "range": 18.0, "speed": 25.0},
		"stat_text": {"damage": "伤害", "count": "数量", "range": "射程"},
	},
	"chain": {
		"name": "雷霆锁链", "kind": "chain",
		"glyph": "雷", "color": Color("a9b8d8"), "icon": "",
		"desc": "在敌人之间弹射的闪电，越密集越爽。",
		"base": {"damage": 18.0, "cooldown": 2.60, "chains": 3.0, "range": 300.0},
		"growth": {"damage": 7.0, "cooldown": -0.18, "chains": 0.7, "range": 18.0},
		"stat_text": {"damage": "伤害", "chains": "跳数", "range": "射程"},
	},
	"sanctuary": {
		"name": "圣水领域", "kind": "zone",
		"glyph": "水", "color": Color("9cc4bd"), "icon": "",
		"desc": "在敌人最密处泼洒圣水，留下持续灼烧的水洼。",
		"base": {"damage": 8.0, "cooldown": 4.80, "radius": 78.0, "duration": 4.0, "tick": 0.4},
		"growth": {"damage": 3.2, "cooldown": -0.35, "radius": 10.0, "duration": 0.5},
		"stat_text": {"damage": "每秒伤害", "radius": "范围", "cooldown": "冷却"},
	},
	# ---- 近战
	"whirl": {
		"name": "旋风斩", "kind": "spin",
		"glyph": "旋", "color": Color("e6d2a0"), "icon": "",
		"desc": "原地旋身一圈半，刀光扫过周身所有敌人。",
		"base": {"damage": 13.0, "cooldown": 2.30, "radius": 92.0, "hits": 2.0, "knock": 110.0},
		"growth": {"damage": 4.5, "cooldown": -0.16, "radius": 9.0, "hits": 0.5, "knock": 10.0},
		"stat_text": {"damage": "伤害", "hits": "段数", "radius": "半径", "cooldown": "冷却"},
	},
	"thornwhip": {
		"name": "荆棘长鞭", "kind": "whip",
		"glyph": "鞭", "color": Color("b9cc86"), "icon": "",
		"desc": "朝面向方向甩出长鞭，一条线上的敌人全抽飞。",
		"base": {"damage": 21.0, "cooldown": 1.55, "length": 250.0, "width": 74.0, "knock": 210.0},
		"growth": {"damage": 7.0, "cooldown": -0.09, "length": 22.0, "width": 6.0, "knock": 20.0},
		"stat_text": {"damage": "伤害", "length": "长度", "width": "宽度", "cooldown": "冷却"},
	},
	# ---- 弹道
	"arrowfan": {
		"name": "箭雨", "kind": "fan",
		"glyph": "箭", "color": Color("cdb98a"), "icon": "",
		"desc": "朝最近的敌人撒出一把箭，呈扇形钉过去。",
		"base": {"damage": 10.0, "cooldown": 1.35, "count": 5.0, "pierce": 1.0, "speed": 620.0, "spread": 52.0, "range": 360.0},
		"growth": {"damage": 3.0, "cooldown": -0.07, "count": 1.0, "pierce": 0.3, "speed": 20.0},
		"stat_text": {"damage": "伤害", "count": "箭数", "pierce": "穿透", "range": "射程"},
	},
	"arcring": {
		"name": "奥术回环", "kind": "ring",
		"glyph": "环", "color": Color("b39be0"), "icon": "",
		"desc": "向四面八方喷出一圈奥术光球，每轮错开半个角度。",
		"base": {"damage": 11.0, "cooldown": 1.90, "count": 8.0, "pierce": 1.0, "speed": 380.0, "range": 240.0},
		"growth": {"damage": 3.5, "cooldown": -0.12, "count": 2.0, "pierce": 0.2, "speed": 10.0},
		"stat_text": {"damage": "伤害", "count": "弹数", "pierce": "穿透", "range": "射程"},
	},
	# ---- 法术
	"meteor": {
		"name": "陨星术", "kind": "strike",
		"glyph": "陨", "color": Color("e8935a"), "icon": "",
		"desc": "在远处的敌人头顶召下陨石，砸出范围伤害——落点有预警，3 级起落地留火。",
		"base": {"damage": 32.0, "cooldown": 2.80, "falls": 2.0, "radius": 72.0, "range": 430.0},
		"growth": {"damage": 11.0, "cooldown": -0.22, "falls": 0.5, "radius": 8.0},
		"stat_text": {"damage": "伤害", "falls": "落石", "radius": "范围", "cooldown": "冷却"},
	},
	"lance": {
		"name": "圣光射线", "kind": "beam",
		"glyph": "耀", "color": Color("f3dfa8"), "icon": "",
		"desc": "朝最近的敌人射出一道贯穿光线，一条线上的敌人全吃；3 级起同时射两道。",
		"base": {"damage": 26.0, "cooldown": 2.40, "length": 460.0, "width": 40.0, "knock": 90.0},
		"growth": {"damage": 9.0, "cooldown": -0.18, "length": 26.0, "width": 4.0, "knock": 10.0},
		"stat_text": {"damage": "伤害", "length": "射程", "width": "宽度", "cooldown": "冷却"},
	},
	"fireball": {
		"name": "爆裂火球", "kind": "lob",
		"glyph": "爆", "color": Color("ef7f4a"), "icon": "",
		"desc": "把火球抛进怪堆，落地炸开并留下一片火。",
		"base": {"damage": 30.0, "cooldown": 2.70, "count": 1.0, "radius": 84.0, "range": 320.0, "duration": 1.6},
		"growth": {"damage": 10.0, "cooldown": -0.24, "count": 0.5, "radius": 9.0, "duration": 0.25},
		"stat_text": {"damage": "伤害", "count": "数量", "radius": "范围", "duration": "留火", "cooldown": "冷却"},
	},
	"frostwave": {
		"name": "冰霜冲击", "kind": "frost",
		"glyph": "霜", "color": Color("a8d8ee"), "icon": "",
		"desc": "以自身为中心荡开一圈寒气，冻慢周围所有敌人。",
		"base": {"damage": 18.0, "cooldown": 3.40, "radius": 150.0, "slow": 0.45, "duration": 2.5, "speed": 400.0},
		"growth": {"damage": 6.0, "cooldown": -0.24, "radius": 18.0, "slow": 0.06, "duration": 0.3},
		"stat_text": {"damage": "伤害", "radius": "范围", "slow": "减速", "duration": "持续", "cooldown": "冷却"},
	},
	"willowisp": {
		"name": "幽魂灯", "kind": "summon",
		"glyph": "魂", "color": Color("b9a6e0"), "icon": "",
		"desc": "召来绕身飘荡的幽魂灯，自动朝附近的敌人吐光弹。",
		"base": {"damage": 9.0, "cooldown": 0.80, "count": 1.0, "range": 300.0, "speed": 440.0},
		"growth": {"damage": 3.0, "cooldown": -0.06, "count": 0.5, "range": 14.0, "speed": 10.0},
		"stat_text": {"damage": "伤害", "count": "灯数", "range": "射程", "cooldown": "间隔"},
	},
}

# ---------------------------------------------------------------- 被动
const PASSIVES := {
	"might":  {"name": "力量", "glyph": "力", "color": Color("c8705a"), "max": 5, "desc": "全部武器伤害 +12%",
		"apply": {"damage": 0.12}},
	"haste":  {"name": "急速", "glyph": "速", "color": Color("d9b45a"), "max": 5, "desc": "攻击冷却 -8%",
		"apply": {"cd": 0.08}},
	"swift":  {"name": "疾行", "glyph": "行", "color": Color("8fae7a"), "max": 5, "desc": "移动速度 +7%",
		"apply": {"speed": 0.07}},
	"vigor":  {"name": "体魄", "glyph": "体", "color": Color("c08080"), "max": 5, "desc": "生命上限 +20，并立刻回复",
		"apply": {"hp": 20.0}},
	"armor":  {"name": "铁甲", "glyph": "甲", "color": Color("9aa4ad"), "max": 4, "desc": "受到伤害 -5%",
		"apply": {"armor": 0.05}},
	"magnet": {"name": "磁石", "glyph": "磁", "color": Color("a89ac4"), "max": 4, "desc": "经验拾取范围 +37.5%",
		"apply": {"pickup": 0.375}},
	"luck":   {"name": "幸运", "glyph": "运", "color": Color("e0c060"), "max": 5, "desc": "暴击率 +6%",
		"apply": {"crit": 0.06}},
	"regen":  {"name": "再生", "glyph": "愈", "color": Color("8fb89a"), "max": 5, "desc": "每秒回复 0.5 生命",
		"apply": {"regen": 0.5}},
	"expanse":{"name": "扩张", "glyph": "扩", "color": Color("c4a0c0"), "max": 5, "desc": "技能范围 +10%",
		"apply": {"area": 0.10}},
	# ---- 命中触发（概率与强度写在 world._roll_procs：基础值 + apply × 等级；只有"直接命中"才判定）
	"ignite":  {"name": "引燃", "glyph": "燃", "color": Color("e0874a"), "max": 3, "desc": "命中有概率点燃敌人，3 秒内持续掉血",
		"apply": {"ignite": 0.05, "burn": 3.0}, "detail_per": "概率 12%+5%/级 · 每秒 6+3/级"},
	"frost":   {"name": "霜寒", "glyph": "霜", "color": Color("9fd0e6"), "max": 3, "desc": "命中附带寒气，有概率使敌人减速 1.6 秒",
		"apply": {"chill": 0.10}, "detail_per": "概率 20%+10%/级 · 减速 25%+10%/级"},
	"leech":   {"name": "噬血", "glyph": "噬", "color": Color("c05858"), "max": 3, "desc": "命中有概率回复 1 点生命",
		"apply": {"leech": 0.02}, "detail_per": "概率 3%+2%/级"},
	"echo":    {"name": "回响", "glyph": "响", "color": Color("e0d2a8"), "max": 3, "desc": "命中有概率朝另一个敌人弹出一枚灵弹（60% 伤害）",
		"apply": {"echo": 0.04}, "detail_per": "概率 8%+4%/级"},
}

# ---------------------------------------------------------------- 主动技能（保命）
# 每局在备战页选 2 个带入（槽1=Q、槽2=E），每个技能有每局有限的次数，用完即止，
# 不随升级恢复。效果全部复用现有系统（iframes / heal / nova / 击退 / move_mult 减速）。
const ACTIVE_SKILLS := {
	"aegis": {"name": "圣盾", "glyph": "盾", "color": Color("e3c273"), "charges": 2,
		"desc": "获得 3 秒无敌，被怪围死前最后的底牌。"},
	"heal": {"name": "圣疗", "glyph": "疗", "color": Color("8fb89a"), "charges": 2,
		"desc": "立刻回复 45% 最大生命。"},
	"dash": {"name": "疾风步", "glyph": "疾", "color": Color("9cc4bd"), "charges": 2,
		"desc": "朝移动方向瞬移 240 像素，途中 0.8 秒无敌——突围专用。"},
	"freeze": {"name": "时之禁锢", "glyph": "禁", "color": Color("9d86cc"), "charges": 1, "unlock": 120,
		"desc": "全场敌人减速 70%，持续 5 秒。"},
	"shockwave": {"name": "震退新星", "glyph": "震", "color": Color("d08055"), "charges": 2,
		"desc": "炸开 360 范围冲击，伤害并大幅击退周围敌人。"},
	"judgment": {"name": "天罚", "glyph": "罚", "color": Color("f0d79a"), "charges": 1, "unlock": 240,
		"desc": "审判 480 范围内所有敌人：高额伤害与击退。"},
	# ---- 进攻型
	"rage":   {"name": "狂化", "glyph": "狂", "color": Color("d9604c"), "charges": 1, "unlock": 150,
		"desc": "6 秒内攻击速度翻倍、伤害 +30%、移速 +15%——把场子清干净。"},
	"storm":  {"name": "雷暴", "glyph": "暴", "color": Color("a9b8d8"), "charges": 1, "unlock": 180,
		"desc": "4 秒内在身边接连劈下 8 道落雷，每道都砸进怪堆。"},
	# ---- 清场型（固定大额伤害，不吃武器加成，保底清杂兵）
	# 带 "unlock" 字段的强力技能需在圣坛「主动技」页用魂晶买断（一次解锁永久可用）；
	# 主动技能 11 个里锁 7 个、免费 4 个基础保命技，比例约 2/3
	"purge":   {"name": "湮灭领域", "glyph": "湮", "color": Color("c9d6f0"), "charges": 1, "unlock": 300,
		"desc": "湮灭身周 380 范围：400 点固定伤害清空杂兵，精英亦受重创。"},
	"cannon":  {"name": "破军光炮", "glyph": "炮", "color": Color("f3dfa8"), "charges": 2, "unlock": 220,
		"desc": "朝面朝方向轰出 620 长的贯穿光炮，直线上敌人受 320 点固定伤害。"},
	"execute": {"name": "处决", "glyph": "决", "color": Color("b8554e"), "charges": 1, "unlock": 360,
		"desc": "处决身周 190 范围内的所有敌人——精英也难逃一死（BOSS 除外）。"},
}

# ---------------------------------------------------------------- 职业专属局内技能
# 每个职业两条专属卡线（升级三选一只对该职业出现）：一条机制、一条数值。
# 机制线的运行时数值按「基础+每级增量」写死在挂钩处（world/weapon），
# detail_per 只是给玩家看的文案；apply 走通用加成 key，随 recalc 合并。
const HERO_SKILLS := {
	"knight": [
		{"id": "knight_riposte", "name": "不屈怒火", "glyph": "怒", "color": Color("c8705a"), "max": 3,
			"desc": "受到伤害时向四周炸出反击冲击，把贴脸的怪轰开",
			"detail_per": "伤害 8+6/级 · 半径 64+16/级"},
		{"id": "knight_bulwark", "name": "钢铁之躯", "glyph": "壁", "color": Color("9aa4ad"), "max": 3,
			"desc": "减伤 +5%/级，与铁甲共享减伤上限", "apply": {"armor": 0.05}},
		{"id": "knight_aegis", "name": "金身", "glyph": "金", "color": Color("e3c273"), "max": 3,
			"desc": "周期性获得 2 秒无敌，铁甲泛起金光",
			"detail_per": "间隔 20-4/级 秒"},
		{"id": "knight_stomp", "name": "重踏", "glyph": "踏", "color": Color("b8554e"), "max": 3,
			"desc": "周期性践踏大地，伤害并减速周围敌人",
			"detail_per": "伤害 10+6/级 · 半径 90+18/级 · 减速 35%"},
		{"id": "knight_vigor", "name": "血牛", "glyph": "血", "color": Color("c08080"), "max": 3,
			"desc": "生命上限 +25/级，并立刻回复", "apply": {"hp": 25.0}},
	],
	"mage": [
		{"id": "mage_ember", "name": "余烬共鸣", "glyph": "烬", "color": Color("d08055"), "max": 3,
			"desc": "击杀敌人有概率在其倒下处留下 2 秒火池",
			"detail_per": "概率 12%+6%/级"},
		{"id": "mage_catalyst", "name": "灰烬催化", "glyph": "催", "color": Color("e8d493"), "max": 3,
			"desc": "全部武器伤害 +8%/级", "apply": {"damage": 0.08}},
		{"id": "mage_spark", "name": "连锁火花", "glyph": "链", "color": Color("f0d79a"), "max": 3,
			"desc": "光弹命中后概率弹向最近的另一名敌人（子弹伤害 50%）",
			"detail_per": "概率 30%+10%/级"},
		{"id": "mage_haste", "name": "急速咒咏", "glyph": "咏", "color": Color("d9b45a"), "max": 3,
			"desc": "攻击冷却 -6%/级", "apply": {"cd": 0.06}},
		{"id": "mage_pact", "name": "脆弱咒契", "glyph": "契", "color": Color("b8554e"), "max": 3,
			"desc": "伤害 +12%/级，代价是生命上限 -8%/级——法师的活法",
			"apply": {"damage": 0.12, "hp_mult": -0.08}},
	],
	"ranger": [
		{"id": "ranger_insight", "name": "弱点洞察", "glyph": "洞", "color": Color("8fae7a"), "max": 3,
			"desc": "命中时概率洞穿敌人弱点 2 秒，期间受伤 +15%（与灼印/魂印同源）",
			"detail_per": "概率 18%+7%/级"},
		{"id": "ranger_wind", "name": "风之行者", "glyph": "风", "color": Color("a8bbb0"), "max": 3,
			"desc": "移动速度 +6%/级", "apply": {"speed": 0.06}},
		{"id": "ranger_roll", "name": "翻滚闪避", "glyph": "滚", "color": Color("9cc4bd"), "max": 3,
			"desc": "周期性自动朝移动方向翻滚，翻滚中无敌",
			"detail_per": "间隔 12-3/级 秒 · 距离 140+30/级"},
		{"id": "ranger_scavenge", "name": "拾荒", "glyph": "拾", "color": Color("b99a55"), "max": 3,
			"desc": "拾取范围 +20%/级，魂晶获取 +8%/级", "apply": {"pickup": 0.20, "gold": 0.08}},
		{"id": "ranger_gale", "name": "风声猎猎", "glyph": "猎", "color": Color("8fb89a"), "max": 3,
			"desc": "受到伤害 -8%/级，跑得快的人连刀风都追不上", "apply": {"hurt": -0.08}},
	],
	"sister": [
		{"id": "sister_grace", "name": "圣愈之盾", "glyph": "愈", "color": Color("d8a45e"), "max": 3,
			"desc": "环绕圣盾每次命中概率回复 1 点生命",
			"detail_per": "概率 14%+6%/级"},
		{"id": "sister_lamp", "name": "不灭灯焰", "glyph": "灯", "color": Color("e0c060"), "max": 3,
			"desc": "每秒回复 0.4/级 生命", "apply": {"regen": 0.4}},
		{"id": "sister_candle", "name": "烛照", "glyph": "烛", "color": Color("e8d493"), "max": 3,
			"desc": "周期性自动放出一圈圣光冲击，替你推开黑暗",
			"detail_per": "伤害 12+7/级 · 半径 100+16/级"},
		{"id": "sister_gospel", "name": "福音", "glyph": "福", "color": Color("c9bfa9"), "max": 3,
			"desc": "生命上限 +20/级，并立刻回复", "apply": {"hp": 20.0}},
		{"id": "sister_calm", "name": "静谧", "glyph": "静", "color": Color("9cc4bd"), "max": 3,
			"desc": "受到伤害 -6%/级，她送走过太多人，所以不怕", "apply": {"hurt": -0.06}},
	],
	"dancer": [
		{"id": "dancer_overload", "name": "电磁过载", "glyph": "雷", "color": Color("9d86cc"), "max": 3,
			"desc": "一道雷命中 3 个目标以上时，在落点炸出靛紫冲击",
			"detail_per": "伤害 8+5/级 · 半径 56+12/级"},
		{"id": "dancer_voltage", "name": "高压电流", "glyph": "压", "color": Color("b7a0e0"), "max": 3,
			"desc": "暴击率 +4%/级", "apply": {"crit": 0.04}},
		{"id": "dancer_bolt", "name": "雷云落雷", "glyph": "云", "color": Color("a9b8d8"), "max": 3,
			"desc": "周期性在敌群最密处召下一道落雷",
			"detail_per": "伤害 14+8/级 · 半径 110+18/级"},
		{"id": "dancer_field", "name": "静电场", "glyph": "场", "color": Color("c8cdd6"), "max": 3,
			"desc": "周身静电持续麻痹贴近的敌人，造成伤害并减速",
			"detail_per": "伤害 3+2/级 · 半径 70+10/级 · 减速 30%"},
		{"id": "dancer_tempo", "name": "急拍", "glyph": "拍", "color": Color("e0c060"), "max": 3,
			"desc": "攻击冷却 -5%/级，铃响得更急", "apply": {"cd": 0.05}},
	],
}


# ---------------------------------------------------------------- 敌人
const ENEMIES := {
	"skeleton": {"name": "骷髅兵", "hp": 30.0, "speed": 90.0, "damage": 8.0, "xp": 1.0, "radius": 18.0,
		"height": 70.0, "gold": 0.05, "sprite": "skeleton", "windup": 0.0},
	"ghoul":    {"name": "腐尸", "hp": 54.0, "speed": 70.0, "damage": 13.0, "xp": 2.0, "radius": 22.0,
		"height": 82.0, "gold": 0.08, "sprite": "ghoul", "windup": 0.0},
	"bat":      {"name": "墓蝠", "hp": 17.0, "speed": 158.0, "damage": 6.0, "xp": 1.0, "radius": 13.0,
		"height": 48.0, "gold": 0.04, "sprite": "bat", "windup": 0.0, "erratic": 1.0},
	"wraith":   {"name": "哀嚎幽魂", "hp": 46.0, "speed": 84.0, "damage": 11.0, "xp": 2.0, "radius": 19.0,
		"height": 78.0, "gold": 0.09, "sprite": "wraith", "windup": 0.0, "ghost": 1.0},
	"imp":      {"name": "熔岩小鬼", "hp": 34.0, "speed": 112.0, "damage": 9.0, "xp": 1.0, "radius": 17.0,
		"height": 66.0, "gold": 0.07, "sprite": "imp", "windup": 0.0, "erratic": 0.5},
	"golem":    {"name": "石像魔", "hp": 138.0, "speed": 52.0, "damage": 20.0, "xp": 4.0, "radius": 28.0,
		"height": 96.0, "gold": 0.18, "sprite": "golem", "windup": 0.0},
}

const BOSSES := {
	"boss_guard": {"name": "地牢守卫·格雷姆", "hp": 2600.0, "speed": 84.0, "damage": 28.0, "xp": 70.0,
		"radius": 48.0, "height": 196.0, "gold": 1.0, "sprite": "boss_guard", "boss": true},
	"boss_lich":  {"name": "亡灵君王·瓦洛斯", "hp": 3000.0, "speed": 74.0, "damage": 26.0, "xp": 80.0,
		"radius": 46.0, "height": 190.0, "gold": 1.0, "sprite": "boss_lich", "boss": true},
	"boss_demon": {"name": "深渊领主·卡尔", "hp": 3400.0, "speed": 88.0, "damage": 32.0, "xp": 90.0,
		"radius": 50.0, "height": 206.0, "gold": 1.0, "sprite": "boss_demon", "boss": true},
}

# ---------------------------------------------------------------- 地图
const MAPS := {
	"dungeon": {
		"name": "腐旧地牢", "danger": 1, "bg": "floor_dungeon",
		"ambient": Color(1.0, 0.96, 0.92), "overlay": Color(0.10, 0.08, 0.10, 0.18),
		"base": Color("2b2219"),
		"desc": "铁链、霉斑和从没清干净的怪物。新手屠夫的练兵场。",
		"pool": {"skeleton": 6.0, "ghoul": 1.2, "bat": 2.6},
		"elite": "ghoul", "boss": "boss_guard", "hp_mult": 1.0,
	},
	"grave": {
		"name": "荒芜墓园", "danger": 2, "bg": "floor_grave",
		"ambient": Color(0.90, 0.96, 0.98), "overlay": Color(0.06, 0.10, 0.12, 0.22),
		"base": Color("1f2725"),
		"desc": "雾比石头还冷。幽魂会从墓碑后面贴脸出现。",
		"pool": {"ghoul": 2.6, "wraith": 4.0, "bat": 2.0},
		"elite": "wraith", "boss": "boss_lich", "hp_mult": 1.18,
	},
	"abyss": {
		"name": "熔火深渊", "danger": 3, "bg": "floor_abyss",
		"ambient": Color(1.05, 0.92, 0.86), "overlay": Color(0.16, 0.06, 0.05, 0.20),
		"base": Color("26140f"),
		"desc": "地面烫脚，怪物烫手。出口据说在更深的地方。",
		"pool": {"imp": 4.6, "golem": 1.2, "bat": 1.8},
		"elite": "imp", "boss": "boss_demon", "hp_mult": 1.35,
	},
}

# ---------------------------------------------------------------- 元进度（圣坛）
const META := {
	"vitality": {"name": "体魄", "glyph": "体", "max": 10, "cost": 25.0, "step": 18.0,
		"desc": "每级生命上限 +12", "apply": {"hp": 12.0}},
	"power":    {"name": "力量", "glyph": "力", "max": 10, "cost": 30.0, "step": 22.0,
		"desc": "每级伤害 +6%", "apply": {"damage": 0.06}},
	"agility":  {"name": "灵巧", "glyph": "速", "max": 8, "cost": 28.0, "step": 20.0,
		"desc": "每级攻速 +3%", "apply": {"cd": 0.03}},
	"stride":   {"name": "长腿", "glyph": "行", "max": 8, "cost": 24.0, "step": 18.0,
		"desc": "每级移速 +4%", "apply": {"speed": 0.04}},
	"greed":    {"name": "贪婪", "glyph": "魂", "max": 5, "cost": 40.0, "step": 30.0,
		"desc": "每级魂晶获取 +12%", "apply": {"gold": 0.12}},
	"pull":     {"name": "引力", "glyph": "磁", "max": 5, "cost": 26.0, "step": 18.0,
		"desc": "每级拾取范围 +20%", "apply": {"pickup": 0.20}},
	"fortune":  {"name": "财运", "glyph": "运", "max": 5, "cost": 34.0, "step": 24.0,
		"desc": "每级暴击率 +3%", "apply": {"crit": 0.03}},
	"revive":   {"name": "不屈", "glyph": "生", "max": 2, "cost": 120.0, "step": 180.0,
		"desc": "每级多一次原地复活（半血）", "apply": {"revive": 1.0}},
}


# ---------------------------------------------------------------- 遗物
# 相对独立的第二条线：买断制，随身携带（默认 1 格，可买到第 2 格）。
# apply 走和圣坛同一套 key，引擎侧无需改；特殊规则由 world 读 id 实现。
const RELIC_SLOT_COST := 320

const RELICS := {
	"bloodpact": {"name": "血契", "glyph": "血", "color": Color("b8554e"), "cost": 160,
		"desc": "生命上限 -20%，伤害 +30%", "apply": {"hp_mult": -0.20, "damage": 0.30}},
	"scavenger": {"name": "拾荒者之袋", "glyph": "袋", "color": Color("b99a55"), "cost": 110,
		"desc": "拾取范围 +70%，魂晶获取 -30%", "apply": {"pickup": 0.70, "gold": -0.30}},
	"ember":     {"name": "不灭余烬", "glyph": "烬", "color": Color("c4733c"), "cost": 190,
		"desc": "每 45 秒自动爆发一次烈焰新星，不需要武器", "apply": {}},
	"greedeye":  {"name": "贪婪之瞳", "glyph": "瞳", "color": Color("8f6fb0"), "cost": 170,
		"desc": "精英额外掉 3 颗经验宝石", "apply": {}},
	"glasscloak":{"name": "疾风披风", "glyph": "风", "color": Color("6f9f8c"), "cost": 140,
		"desc": "移速 +18%，但受到的伤害 +15%", "apply": {"speed": 0.18, "hurt": 0.15}},
	"twinblade": {"name": "双刃契约", "glyph": "刃", "color": Color("a0704f"), "cost": 180,
		"desc": "攻击冷却 -25%，伤害 -15%", "apply": {"cd": 0.25, "damage": -0.15}},
	"collector": {"name": "收藏家之手", "glyph": "藏", "color": Color("c8a24a"), "cost": 230,
		"desc": "开局直接升 1 级，多拿一次三选一", "apply": {}},
	"pendulum":  {"name": "钟摆护符", "glyph": "摆", "color": Color("7f93b8"), "cost": 250,
		"desc": "每 60 秒获得 3 秒无敌", "apply": {}},
}

# ---------------------------------------------------------------- 技能树（星盘）
# 每派一张星盘：核心居中心，节点写「环号 ring + 角度 deg」自动排布，parent 决定连线与解锁顺序。
# 点亮即永久生效，不限制点亮数量；但子节点必须先点亮父节点。
const TREE := {
	"holy": {
		"name": "圣光", "color": Color("d8c07a"), "motto": "把光砸下来",
		"intro": "审判之光周期性砸向敌群最密处，是稳妥的范围输出。光柱怎么变强由你说了算：更多、更疼、还是落点烧成火海。",
		"guide": [
			"数量流：急祷 → 锐祷 → 双柱审判 → 天穹——光柱越落越多，清场节奏越来越快",
			"爆发流：炽烈 → 灼印 / 聚焦 → 断罪——单发更疼，精英和 BOSS 的克星",
			"火海流：广照 → 余烬池 → 蔓延 → 永燃——落点全是燃烧地面",
			"生存线：祷者之韧 → 圣辉 → 圣泉——杀怪回血，越战越勇",
			"终局取舍：神罚补二次爆炸 / 永燃烧穿全场 / 天穹光柱成排",
		],
		"nodes": [
			{"id": "holy_core", "name": "审判之光", "glyph": "核", "ring": 0, "deg": 0, "parent": "", "cost": 90,
				"desc": "每 6 秒在敌群最密处落下一道光柱，范围伤害"},
			# 环1：四条主枝
			{"id": "holy_wrath", "name": "炽烈", "glyph": "烈", "ring": 1, "deg": 90, "parent": "holy_core", "cost": 40,
				"desc": "光柱伤害 +40%"},
			{"id": "holy_wide", "name": "广照", "glyph": "广", "ring": 1, "deg": 180, "parent": "holy_core", "cost": 40,
				"desc": "光柱范围 +35%"},
			{"id": "holy_haste", "name": "急祷", "glyph": "急", "ring": 1, "deg": 270, "parent": "holy_core", "cost": 40,
				"desc": "光柱间隔 -1.5 秒"},
			{"id": "holy_vigor", "name": "祷者之韧", "glyph": "韧", "ring": 1, "deg": 0, "parent": "holy_core", "cost": 30,
				"desc": "生命上限 +25，减伤 +5%", "apply": {"hp": 25.0, "armor": 0.05}},
			# 环2：六节点
			{"id": "holy_scorch", "name": "灼印", "glyph": "印", "ring": 2, "deg": 62, "parent": "holy_wrath", "cost": 60,
				"desc": "光柱命中的敌人被灼印 3 秒，期间受到的伤害 +15%；击退翻倍"},
			{"id": "holy_focus", "name": "聚焦", "glyph": "焦", "ring": 2, "deg": 112, "parent": "holy_wrath", "cost": 65,
				"desc": "光柱范围 -20%，伤害 +40%"},
			{"id": "holy_emberpool", "name": "余烬池", "glyph": "烬", "ring": 2, "deg": 150, "parent": "holy_wide", "cost": 70,
				"desc": "光柱落点留下 2 秒燃烧地面"},
			{"id": "holy_reach", "name": "远播", "glyph": "播", "ring": 2, "deg": 205, "parent": "holy_wide", "cost": 50,
				"desc": "光柱范围 +20%"},
			{"id": "holy_crit", "name": "锐祷", "glyph": "锐", "ring": 2, "deg": 285, "parent": "holy_haste", "cost": 55,
				"desc": "暴击率 +12%", "apply": {"crit": 0.12}},
			{"id": "holy_mercy", "name": "圣辉", "glyph": "辉", "ring": 2, "deg": 20, "parent": "holy_vigor", "cost": 60,
				"desc": "击杀敌人有 15% 概率回复 2 点生命"},
			# 环3：六节点
			{"id": "holy_mark", "name": "共鸣", "glyph": "共", "ring": 3, "deg": 55, "parent": "holy_scorch", "cost": 95,
				"desc": "每点亮一个圣光节点，光柱伤害 +2%"},
			{"id": "holy_condemn", "name": "断罪", "glyph": "断", "ring": 3, "deg": 105, "parent": "holy_focus", "cost": 95,
				"desc": "光柱对精英与 Boss 伤害 +45%"},
			{"id": "holy_spread", "name": "蔓延", "glyph": "蔓", "ring": 3, "deg": 140, "parent": "holy_emberpool", "cost": 85,
				"desc": "余烬池半径 +50%，持续 +1 秒"},
			{"id": "holy_grace", "name": "圣泉", "glyph": "泉", "ring": 3, "deg": 350, "parent": "holy_mercy", "cost": 85,
				"desc": "每道光柱命中时回复 3 点生命"},
			{"id": "holy_twin", "name": "双柱审判", "glyph": "双", "ring": 3, "deg": 285, "parent": "holy_crit", "cost": 105,
				"desc": "每次降下两道光柱"},
			{"id": "holy_watch", "name": "守望", "glyph": "守", "ring": 3, "deg": 42, "parent": "holy_mercy", "cost": 90,
				"desc": "生命低于 35% 时，光柱间隔减半"},
			# 环4：三个终局
			{"id": "holy_doom", "name": "神罚", "glyph": "罚", "ring": 4, "deg": 50, "parent": "holy_mark", "cost": 150,
				"desc": "光柱落点 0.35 秒后再炸一次，60% 伤害"},
			{"id": "holy_eternal", "name": "永燃", "glyph": "燃", "ring": 4, "deg": 130, "parent": "holy_spread", "cost": 155,
				"desc": "余烬池上限 3 → 6 处，伤害 +60%"},
			{"id": "holy_zenith", "name": "天穹", "glyph": "穹", "ring": 4, "deg": 300, "parent": "holy_twin", "cost": 170,
				"desc": "光柱 +1，间隔 -1 秒"},
		],
	},
	"flame": {
		"name": "烈焰", "color": Color("c4733c"), "motto": "贴身就是死",
		"intro": "周身常驻灼烧光环——对怪物来说，贴身就是死。怪死连环爆、火环喷不停，满地火池越烧越旺。",
		"guide": [
			"光环流：炽焰 → 焚身 → 炼狱——光环伤害堆到顶，配灰烬减速站桩烧烤",
			"爆炸流：爆燃 → 连锁 → 引信 → 狂爆——怪死连环炸，一片一片带走",
			"火海流：熔核喷发 → 双喷 / 三喷 → 熔城——配地火 / 焦油 / 火葬满地火池",
			"容错线：浴火之躯 + 烬心——挨打也反炸一圈",
			"终局取舍：陨火远程补刀 / 狂爆必炸 / 熔城喷发不停",
		],
		"nodes": [
			{"id": "flame_core", "name": "熔核", "glyph": "核", "ring": 0, "deg": 0, "parent": "", "cost": 90,
				"desc": "周身常驻灼烧光环，持续烧贴身敌人"},
			# 环1：四条主枝
			{"id": "flame_p1", "name": "炽焰", "glyph": "焰", "ring": 1, "deg": 90, "parent": "flame_core", "cost": 35,
				"desc": "光环半径 +30%"},
			{"id": "flame_p2", "name": "爆燃", "glyph": "爆", "ring": 1, "deg": 180, "parent": "flame_core", "cost": 40,
				"desc": "敌人死亡时爆裂，概率 15% → 38%"},
			{"id": "flame_ult", "name": "熔核喷发", "glyph": "喷", "ring": 1, "deg": 270, "parent": "flame_core", "cost": 45,
				"desc": "每 5 秒向四周喷出一圈火环"},
			{"id": "flame_iron", "name": "浴火之躯", "glyph": "躯", "ring": 1, "deg": 0, "parent": "flame_core", "cost": 30,
				"desc": "生命上限 +20，减伤 +8%", "apply": {"hp": 20.0, "armor": 0.08}},
			# 环2：六节点
			{"id": "flame_burn", "name": "焚身", "glyph": "焚", "ring": 2, "deg": 62, "parent": "flame_p1", "cost": 65,
				"desc": "光环伤害 +35%"},
			{"id": "flame_ash", "name": "灰烬", "glyph": "灰", "ring": 2, "deg": 118, "parent": "flame_p1", "cost": 55,
				"desc": "光环内的敌人移动速度 -25%"},
			{"id": "flame_chain", "name": "连锁", "glyph": "链", "ring": 2, "deg": 150, "parent": "flame_p2", "cost": 60,
				"desc": "爆裂范围 +55%"},
			{"id": "flame_fuse", "name": "硫磺", "glyph": "磺", "ring": 2, "deg": 205, "parent": "flame_p2", "cost": 60,
				"desc": "爆裂在落点留下 2 秒燃烧地面"},
			{"id": "flame_double", "name": "双喷", "glyph": "叠", "ring": 2, "deg": 262, "parent": "flame_ult", "cost": 65,
				"desc": "火环连喷两圈"},
			{"id": "flame_ground", "name": "地火", "glyph": "地", "ring": 2, "deg": 300, "parent": "flame_ult", "cost": 55,
				"desc": "火环喷发后原地留下 2.5 秒火池"},
			# 环3：六节点
			{"id": "flame_inferno", "name": "炼狱", "glyph": "狱", "ring": 3, "deg": 60, "parent": "flame_burn", "cost": 100,
				"desc": "光环伤害再 +45%"},
			{"id": "flame_heart", "name": "烬心", "glyph": "芯", "ring": 3, "deg": 112, "parent": "flame_ash", "cost": 90,
				"desc": "受到伤害时 20% 概率立刻爆发一圈火环"},
			{"id": "flame_p3", "name": "引信", "glyph": "信", "ring": 3, "deg": 145, "parent": "flame_chain", "cost": 95,
				"desc": "爆裂伤害 +50%"},
			{"id": "flame_tar", "name": "焦油", "glyph": "焦", "ring": 3, "deg": 192, "parent": "flame_fuse", "cost": 85,
				"desc": "燃烧地面范围 +50%，持续 +1.5 秒"},
			{"id": "flame_triple", "name": "三喷", "glyph": "三", "ring": 3, "deg": 250, "parent": "flame_double", "cost": 105,
				"desc": "火环连喷三圈"},
			{"id": "flame_pyre", "name": "火葬", "glyph": "葬", "ring": 3, "deg": 298, "parent": "flame_ground", "cost": 85,
				"desc": "火池伤害 +60%，半径 +30%"},
			# 环4：三个终局
			{"id": "flame_meteor", "name": "陨火", "glyph": "陨", "ring": 4, "deg": 75, "parent": "flame_inferno", "cost": 150,
				"desc": "每 8 秒在敌群最密处砸下一颗陨石"},
			{"id": "flame_hellfire", "name": "狂爆", "glyph": "狂", "ring": 4, "deg": 150, "parent": "flame_p3", "cost": 160,
				"desc": "爆裂必定触发，伤害再 +30%"},
			{"id": "flame_volcano", "name": "熔城", "glyph": "城", "ring": 4, "deg": 265, "parent": "flame_triple", "cost": 170,
				"desc": "火环喷发间隔 5 秒 → 2.5 秒"},
		],
	},
	"soul": {
		"name": "亡魂", "color": Color("8f6fb0"), "motto": "杀得越多，回得越快",
		"intro": "击杀充能、射出高伤追踪灵魂弹——杀得越多弹幕越密，是滚雪球式的收割流派。",
		"guide": [
			"高频流：贪食 → 群鬼 → 鬼军 → 大收割——触发越来越快，弹幕不断",
			"贯穿流：穿透 → 贯穿 → 虚空——一条线穿到底，配重铸 / 重锤伤害拉满",
			"生存流：溢流 → 噬魂 → 血祭——收割即回血，站得更久杀得更多",
			"爆发流：双魂 + 裂魂 → 残响——魂浪成片炸开，魂印再叠增伤",
			"终局取舍：魂潮弹幕成海 / 大收割越杀越密 / 渡亡越杀越多",
		],
		"nodes": [
			{"id": "soul_core", "name": "灵魂收割", "glyph": "核", "ring": 0, "deg": 0, "parent": "", "cost": 90,
				"desc": "每击杀 8 只怪，射出一枚高伤追踪灵魂弹"},
			# 环1：四条主枝
			{"id": "soul_p1", "name": "贪食", "glyph": "贪", "ring": 1, "deg": 90, "parent": "soul_core", "cost": 35,
				"desc": "触发需求 8 只 → 6 只"},
			{"id": "soul_p2", "name": "穿透", "glyph": "穿", "ring": 1, "deg": 180, "parent": "soul_core", "cost": 35,
				"desc": "灵魂弹穿透 +1"},
			{"id": "soul_p3", "name": "重铸", "glyph": "铸", "ring": 1, "deg": 270, "parent": "soul_core", "cost": 40,
				"desc": "灵魂弹伤害 +50%"},
			{"id": "soul_ult", "name": "溢流", "glyph": "溢", "ring": 1, "deg": 0, "parent": "soul_core", "cost": 45,
				"desc": "每次收割回复 6 点生命并额外掉一颗宝石"},
			# 环2：六节点
			{"id": "soul_swarm", "name": "群鬼", "glyph": "群", "ring": 2, "deg": 62, "parent": "soul_p1", "cost": 60,
				"desc": "触发需求 6 只 → 4 只"},
			{"id": "soul_twin", "name": "双魂", "glyph": "双", "ring": 2, "deg": 118, "parent": "soul_p1", "cost": 65,
				"desc": "每次收割同时射出两枚"},
			{"id": "soul_pierce", "name": "贯穿", "glyph": "贯", "ring": 2, "deg": 150, "parent": "soul_p2", "cost": 55,
				"desc": "穿透再 +2"},
			{"id": "soul_split", "name": "裂魂", "glyph": "裂", "ring": 2, "deg": 205, "parent": "soul_p2", "cost": 60,
				"desc": "灵魂弹命中后炸出一圈魂浪（60% 伤害）"},
			{"id": "soul_heavy", "name": "重锤", "glyph": "锤", "ring": 2, "deg": 262, "parent": "soul_p3", "cost": 65,
				"desc": "灵魂弹伤害再 +40%"},
			{"id": "soul_leech", "name": "噬魂", "glyph": "噬", "ring": 2, "deg": 300, "parent": "soul_ult", "cost": 60,
				"desc": "收割回血 6 → 10，额外掉一颗宝石"},
			# 环3：六节点
			{"id": "soul_legion", "name": "鬼军", "glyph": "军", "ring": 3, "deg": 60, "parent": "soul_swarm", "cost": 100,
				"desc": "触发需求 4 只 → 3 只"},
			{"id": "soul_reap", "name": "割魂", "glyph": "割", "ring": 3, "deg": 112, "parent": "soul_twin", "cost": 90,
				"desc": "灵魂弹击杀敌人时回复 1 枚魂晶"},
			{"id": "soul_void", "name": "虚空", "glyph": "虚", "ring": 3, "deg": 145, "parent": "soul_pierce", "cost": 95,
				"desc": "灵魂弹穿透无限"},
			{"id": "soul_echo", "name": "残响", "glyph": "响", "ring": 3, "deg": 192, "parent": "soul_split", "cost": 85,
				"desc": "魂浪范围 +50%，伤害 +40%"},
			{"id": "soul_mark", "name": "魂印", "glyph": "印", "ring": 3, "deg": 250, "parent": "soul_heavy", "cost": 100,
				"desc": "灵魂弹命中的敌人被魂印 3 秒，期间受伤 +15%"},
			{"id": "soul_blood", "name": "血祭", "glyph": "血", "ring": 3, "deg": 298, "parent": "soul_leech", "cost": 90,
				"desc": "每次收割回复 3% 最大生命"},
			# 环4：三个终局
			{"id": "soul_tide", "name": "魂潮", "glyph": "潮", "ring": 4, "deg": 64, "parent": "soul_legion", "cost": 150,
				"desc": "每 12 杀额外喷出 8 枚扇形魂弹"},
			{"id": "soul_harvest", "name": "大收割", "glyph": "收", "ring": 4, "deg": 116, "parent": "soul_reap", "cost": 160,
				"desc": "触发需求再 -1，灵魂弹伤害 +40%"},
			{"id": "soul_death", "name": "渡亡", "glyph": "渡", "ring": 4, "deg": 158, "parent": "soul_void", "cost": 170,
				"desc": "灵魂弹击杀的敌人有 25% 概率再射出一枚"},
		],
	},
}


static func tree_paths() -> Array:
	return TREE.keys()


static func tree_nodes(path_id: String) -> Array:
	return TREE[path_id]["nodes"]


static func tree_node(id: String) -> Dictionary:
	for pid in TREE.keys():
		for n in TREE[pid]["nodes"]:
			if String(n["id"]) == id:
				var out: Dictionary = n.duplicate()
				out["path"] = pid
				return out
	return {}


static func tree_path_of(id: String) -> String:
	for pid in TREE.keys():
		for n in TREE[pid]["nodes"]:
			if String(n["id"]) == id:
				return String(pid)
	return ""


static func tree_core_id(path_id: String) -> String:
	for n in TREE[path_id]["nodes"]:
		if String(n["parent"]) == "":
			return String(n["id"])
	return ""


static func tree_children(path_id: String, id: String) -> Array:
	var out: Array = []
	for n in TREE[path_id]["nodes"]:
		if String(n["parent"]) == id:
			out.append(String(n["id"]))
	return out


static func tree_depth(path_id: String, id: String) -> int:
	var d := 0
	var cur := id
	while cur != "":
		var n := tree_node(cur)
		if n.is_empty():
			break
		cur = String(n["parent"])
		d += 1
	return d

# ---------------------------------------------------------------- 工具函数
static func sprite_path(key: String) -> String:
	return "res://assets/sprites/%s.png" % key

static func weapon_stats(id: String, lv: int) -> Dictionary:
	var w: Dictionary = WEAPONS[id]
	var s: Dictionary = (w["base"] as Dictionary).duplicate()
	var g: Dictionary = w["growth"]
	var steps: int = maxi(lv - 1, 0)
	for k in g.keys():
		s[k] = float(s.get(k, 0.0)) + float(g[k]) * steps
	if s.has("count"):
		s["count"] = max(1, int(round(float(s["count"]))))
	if s.has("pierce"):
		s["pierce"] = int(floor(float(s["pierce"])))
	if s.has("chains"):
		s["chains"] = max(2, int(round(float(s["chains"]))))
	if s.has("hits"):
		s["hits"] = max(1, int(round(float(s["hits"]))))
	if s.has("falls"):
		s["falls"] = max(1, int(round(float(s["falls"]))))
	if s.has("cooldown"):
		s["cooldown"] = max(float(s["cooldown"]), 0.12)
	return s

static func weapon_level_cap() -> int:
	return 5


# ---------------------------------------------------------------- 无尽模式折算
## 当前波次所在地牢的轮次序号（0 起，每 10 波 +1，不取模——用于难度叠加）
static func endless_stage(wave: int) -> int:
	return int((maxi(wave, 1) - 1) / ENDLESS_STAGE_WAVES)


## 当前波次的地牢 id（三座地牢循环）
static func endless_map_id(wave: int) -> String:
	var stage := endless_stage(wave)
	return String(ENDLESS_STAGE_MAPS[stage % ENDLESS_STAGE_MAPS.size()])


## 当前波次是不是循环后的第几轮（0 = 第一轮 1–30 波）
static func endless_cycle(wave: int) -> int:
	return endless_stage(wave) / ENDLESS_STAGE_MAPS.size()


## 本波事件："boss" = 3 精英 + BOSS；"elite" = 2 精英；"" = 普通波
static func endless_event(wave: int) -> String:
	var w := maxi(wave, 1)
	if w % ENDLESS_STAGE_WAVES == 0:
		return "boss"
	if w % ENDLESS_STAGE_WAVES == 5:
		return "elite"
	return ""


static func endless_hp_mult(wave: int) -> float:
	var x := float(maxi(wave, 1) - 1)
	var stage := float(endless_stage(wave))
	return 1.0 + ENDLESS_HP_FLAT * x + ENDLESS_HP_POW * pow(x, 1.5) + ENDLESS_STAGE_STEP * stage


static func endless_speed_mult(wave: int) -> float:
	return 1.0 + minf(ENDLESS_SPEED_CAP, ENDLESS_SPEED_STEP * float(maxi(wave, 1) - 1))


static func endless_spawn_interval(wave: int) -> float:
	var p := clampf(float(maxi(wave, 1) - 1) / ENDLESS_SPAWN_RAMP_WAVES, 0.0, 1.0)
	return lerpf(0.72, ENDLESS_SPAWN_INTERVAL_MIN, p)


static func endless_batch(wave: int) -> int:
	return mini(ENDLESS_BATCH_MAX, 2 + int(float(maxi(wave, 1) - 1) * ENDLESS_BATCH_STEP))


static func endless_cap(wave: int) -> int:
	return mini(ENDLESS_CAP_MAX, ENDLESS_CAP_BASE + ENDLESS_CAP_STEP * maxi(wave - 1, 0))


static func shorten(v: float) -> String:
	if abs(v - round(v)) < 0.05:
		return str(int(round(v)))
	return "%.1f" % v


# ---------------------------------------------------------------- 特效共享材质
## 加法混合：光叠光会真的烧成白热，是"光污染"观感的根基。
## 所有 FX 节点与 CPUParticles2D 共用这一份材质（伤害飘字 / UI 除外，保持普通混合可读）。
static var _add_blend: CanvasItemMaterial = null

static func fx_material() -> CanvasItemMaterial:
	if _add_blend == null:
		_add_blend = CanvasItemMaterial.new()
		_add_blend.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _add_blend
