## 骨骼纸偶的粗切块区域（法师 / 游侠 / 修女）。
## 这里只写"大概哪一块归谁"，精确轮廓由 tools/rig_cut.gd 裁到不透明像素后
## 烘焙进 scripts/data/skeleton_rigs.gd 的 BAKED 区段。字段含义见 rig_cut.gd 头部注释。
## 坐标 = <key>_idle.png 的原图像素坐标（y 向下）。

const REGIONS := {
	"mage": {
		"image": "res://assets/sprites/anim/mage_idle.png",
		"ref_h": 512,
		"feet": Vector2(265, 512),
		"bones": [
			{"name": "root", "parent": "", "at": Vector2(265, 505)},
			{"name": "body", "parent": "root", "at": Vector2(262, 262)},
			{"name": "head", "parent": "body", "at": Vector2(255, 150)},
			{"name": "arm_back", "parent": "body", "at": Vector2(192, 158)},
			{"name": "arm_front", "parent": "body", "at": Vector2(338, 138)},
			{"name": "drape", "parent": "arm_front", "at": Vector2(352, 166)},
			{"name": "flame", "parent": "arm_front", "at": Vector2(388, 150)},
			{"name": "skirt_l", "parent": "root", "at": Vector2(262, 262)},
			{"name": "skirt_r", "parent": "root", "at": Vector2(262, 262)},
			{"name": "boot_l", "parent": "root", "at": Vector2(232, 330)},
			{"name": "boot_r", "parent": "root", "at": Vector2(300, 330)},
		],
		"parts": [
			# 袍摆两半：沿左前襟内缘斜切，右半向左多包 30px 遮住摆动时张开的缝（袍摆在最底层，区域可以画松）
			{"name": "skirt_l", "bone": "skirt_l", "z": 0, "under": ["boot_l", "arm_back"], "take": [
				Vector2(0, 225), Vector2(256, 225), Vector2(302, 470), Vector2(302, 512), Vector2(0, 512),
			]},
			{"name": "skirt_r", "bone": "skirt_r", "z": 0, "under": ["boot_r", "drape"], "take": [
				Vector2(226, 225), Vector2(530, 225), Vector2(530, 512), Vector2(272, 512), Vector2(272, 470),
			]},
			{"name": "fill_boot_l", "bone": "skirt_l", "z": 1, "fill_of": "boot_l", "host": "skirt_l", "uv_off": Vector2(55, -62), "margin": 6},
			{"name": "fill_boot_r", "bone": "skirt_r", "z": 1, "fill_of": "boot_r", "host": "skirt_r", "uv_off": Vector2(20, -50), "margin": 6},
			# 靴子压在袍摆上，轮廓要描紧
			{"name": "boot_l", "bone": "boot_l", "z": 2, "take": [
				Vector2(191, 455), Vector2(231, 455), Vector2(230, 470), Vector2(231, 482),
				Vector2(231, 497), Vector2(226, 504), Vector2(162, 504), Vector2(160, 496),
				Vector2(172, 492), Vector2(184, 484), Vector2(190, 474), Vector2(192, 462),
			]},
			{"name": "boot_r", "bone": "boot_r", "z": 2, "take": [
				Vector2(302, 456), Vector2(333, 456), Vector2(337, 470), Vector2(343, 484),
				Vector2(350, 494), Vector2(349, 504), Vector2(340, 509), Vector2(306, 508),
				Vector2(300, 500), Vector2(299, 480),
			]},
			# 上半身：肩披 + 胸前系带 + 腰带；垂到腰带下的卷轴/右 pouch 一并带走（cut 只到腰带下沿，袍摆因此保有一圈重叠余量）
			{"name": "torso", "bone": "body", "z": 3, "under": ["head", "arm_back", "drape", "arm_front"], "take": [
				Vector2(150, 95), Vector2(356, 95), Vector2(358, 250), Vector2(312, 250),
				Vector2(312, 302), Vector2(180, 302), Vector2(180, 250), Vector2(150, 250),
			], "cut": [
				Vector2(150, 95), Vector2(356, 95), Vector2(358, 248), Vector2(150, 248),
			]},
			{"name": "fill_arm_back", "bone": "body", "z": 3, "fill_of": "arm_back", "host": "torso", "uv_off": Vector2(85, 0), "margin": 5},
			{"name": "fill_drape_t", "bone": "body", "z": 3, "fill_of": "drape", "host": "torso", "uv_off": Vector2(-75, 0), "margin": 4},
			{"name": "fill_drape_s", "bone": "skirt_r", "z": 1, "fill_of": "drape", "host": "skirt_r", "uv_off": Vector2(-80, 0), "margin": 4},
			# 左臂：垂下的宽袖 + 手。内侧贴着前襟要描紧，外侧是透明可以画松
			{"name": "arm_back", "bone": "arm_back", "z": 4, "under": ["head", "pouch_l"], "take": [
				Vector2(110, 160), Vector2(201, 160), Vector2(197, 190), Vector2(191, 230),
				Vector2(189, 270), Vector2(170, 272), Vector2(168, 300), Vector2(162, 320),
				Vector2(138, 322), Vector2(120, 300), Vector2(112, 262), Vector2(108, 230),
			]},
			{"name": "pouch_l", "bone": "body", "z": 5, "take": [
				Vector2(186, 230), Vector2(218, 228), Vector2(218, 272), Vector2(190, 270), Vector2(184, 255),
			]},
			# 右前臂垂下来的那片袖布（受重力下垂，动画里对手臂做反向补偿）；左缘贴躯干要紧
			{"name": "drape", "bone": "drape", "z": 6, "under": ["arm_front"], "take": [
				Vector2(334, 126), Vector2(400, 126), Vector2(400, 300), Vector2(336, 305),
				Vector2(331, 250), Vector2(332, 180),
			]},
			# 右臂：上臂 + 托焰的前臂 + 手套。手套与火焰交界处描紧（火焰在它下层）
			{"name": "flame", "bone": "flame", "z": 6, "alpha": 0.06, "under": ["arm_front"], "take": [
				Vector2(340, 0), Vector2(440, 0), Vector2(440, 150), Vector2(340, 150),
			]},
			{"name": "arm_front", "bone": "arm_front", "z": 7, "take": [
				Vector2(334, 116), Vector2(345, 118), Vector2(352, 146), Vector2(378, 124),
				Vector2(393, 120), Vector2(407, 125), Vector2(410, 140), Vector2(399, 151),
				Vector2(384, 158), Vector2(374, 170), Vector2(352, 177), Vector2(338, 177),
				Vector2(334, 150),
			]},
			# 兜帽（含左侧垂下的尖角披檐）：take 多含一圈颈部重叠余量，cut 收在帽檐内侧
			{"name": "head", "bone": "head", "z": 9, "take": [
				Vector2(140, 0), Vector2(312, 0), Vector2(346, 92), Vector2(342, 120),
				Vector2(334, 150), Vector2(300, 168), Vector2(240, 162), Vector2(178, 170),
				Vector2(150, 154), Vector2(140, 110),
			], "cut": [
				Vector2(140, 0), Vector2(362, 0), Vector2(354, 112), Vector2(330, 130),
				Vector2(288, 140), Vector2(240, 148), Vector2(178, 168), Vector2(150, 150),
				Vector2(140, 100),
			]},
		],
	},

	"ranger": {
		"image": "res://assets/sprites/anim/ranger_idle.png",
		"ref_h": 512,
		"feet": Vector2(233.5, 512),
		"bones": [
			{"name": "root", "parent": "", "at": Vector2(233, 505)},
			{"name": "torso", "parent": "root", "at": Vector2(262, 222)},
			{"name": "head", "parent": "torso", "at": Vector2(268, 112)},
			{"name": "arm_back", "parent": "torso", "at": Vector2(192, 152)},
			{"name": "arm_front", "parent": "torso", "at": Vector2(306, 150)},
			{"name": "bow", "parent": "arm_front", "at": Vector2(334, 282)},
			{"name": "cape_l", "parent": "torso", "at": Vector2(196, 124)},
			{"name": "cape_r", "parent": "torso", "at": Vector2(316, 132)},
			{"name": "thigh_l", "parent": "root", "at": Vector2(212, 332)},
			{"name": "shin_l", "parent": "thigh_l", "at": Vector2(206, 396)},
			{"name": "thigh_r", "parent": "root", "at": Vector2(270, 332)},
			{"name": "shin_r", "parent": "thigh_r", "at": Vector2(280, 396)},
		],
		"parts": [
			# 层级（后→前）：靴子 < 披风 < 大腿 < 躯干 < 手臂 < 肩披/兜帽 < 箭袋
			# 只有"下层"在 under 里排除"上层"；上层部件的轮廓一律描紧
			{"name": "shin_l", "bone": "shin_l", "z": 0, "under": ["cape_l"], "take": [
				Vector2(140, 384), Vector2(240, 384), Vector2(240, 512), Vector2(140, 512),
			]},
			{"name": "shin_r", "bone": "shin_r", "z": 0, "under": ["cape_r", "shin_l"], "take": [
				Vector2(228, 384), Vector2(340, 384), Vector2(340, 512), Vector2(228, 512),
			]},
			# 长披风：右缘贴着左腿外侧、左靴上缘走
			{"name": "cape_l", "bone": "cape_l", "z": 1, "under": ["cape_sh", "head", "torso", "pouch_l", "arm_back", "thigh_l"], "take": [
				Vector2(48, 100), Vector2(206, 100), Vector2(206, 310), Vector2(176, 318),
				Vector2(174, 382), Vector2(168, 420), Vector2(160, 445), Vector2(152, 470),
				Vector2(120, 452), Vector2(70, 425), Vector2(48, 340),
			]},
			{"name": "cape_r", "bone": "cape_r", "z": 1, "under": ["head", "quiver", "torso", "arm_front", "bow_limb", "bow_string", "thigh_r"], "take": [
				Vector2(300, 92), Vector2(356, 92), Vector2(356, 430), Vector2(318, 432),
				Vector2(306, 410), Vector2(300, 384),
			]},
			# 大腿：上缘伸到衣摆下面留余量（衣摆会切掉露出来的部分），左右贴紧裤腿轮廓
			{"name": "thigh_l", "bone": "thigh_l", "z": 2, "under": ["torso"], "take": [
				Vector2(168, 296), Vector2(240, 296), Vector2(240, 404), Vector2(168, 404),
			]},
			{"name": "thigh_r", "bone": "thigh_r", "z": 2, "under": ["torso"], "take": [
				Vector2(232, 296), Vector2(302, 296), Vector2(302, 404), Vector2(232, 404),
			]},
			# 躯干：围巾 + 皮胸甲 + 腰带 + 流苏衣摆，整圈描紧。下缘沿流苏底边走，两条裤腿从缝里露出来的地方避开
			{"name": "torso", "bone": "torso", "z": 3, "under": ["head", "quiver", "cape_sh", "arm_back", "arm_front"], "take": [
				Vector2(199, 96), Vector2(322, 96), Vector2(321, 205), Vector2(335, 205),
				Vector2(335, 306), Vector2(316, 306), Vector2(316, 312), Vector2(310, 341),
				Vector2(292, 341), Vector2(276, 337), Vector2(272, 319), Vector2(262, 323),
				Vector2(256, 319), Vector2(252, 337), Vector2(240, 339), Vector2(224, 335),
				Vector2(221, 319), Vector2(212, 323), Vector2(207, 319), Vector2(204, 335),
				Vector2(190, 335), Vector2(176, 331), Vector2(168, 323), Vector2(166, 300),
				Vector2(168, 274), Vector2(192, 272), Vector2(193, 218), Vector2(205, 216),
			]},
			{"name": "fill_arm_back_cape", "bone": "cape_l", "z": 1, "fill_of": "arm_back", "host": "cape_l", "uv_off": Vector2(-18, 70), "margin": 5},
			{"name": "fill_arm_back_torso", "bone": "torso", "z": 3, "fill_of": "arm_back", "host": "torso", "uv_off": Vector2(45, 0), "margin": 5},
			{"name": "fill_arm_front_torso", "bone": "torso", "z": 3, "fill_of": "arm_front", "host": "torso", "uv_off": Vector2(-50, 0), "margin": 4},
			# 上臂补片：原画里被披风盖住看不见。画在所有人身后，平时被披风压住；
			# 掷匕把手臂抡到脑后时它从披风下探出来，把肩和护腕接上（采样袖子的布料）
			{"name": "arm_up", "bone": "arm_back", "z": 0, "uv_rect": Rect2(165, 168, 34, 36), "poly": [
				Vector2(168, 150), Vector2(204, 150), Vector2(206, 212), Vector2(158, 212),
			]},
			# 空着的左手（画面左）：深色袖子 + 护腕 + 手。左上沿披风破边斜切，右侧贴胸甲和腰包
			{"name": "arm_back", "bone": "arm_back", "z": 4, "under": ["cape_sh", "pouch_l"], "take": [
				Vector2(150, 198), Vector2(156, 190), Vector2(166, 182), Vector2(181, 171),
				Vector2(200, 160), Vector2(206, 156), Vector2(206, 204), Vector2(196, 206),
				Vector2(194, 268), Vector2(199, 276), Vector2(200, 302), Vector2(190, 307),
				Vector2(167, 305), Vector2(161, 296), Vector2(163, 274), Vector2(156, 268),
				Vector2(153, 212),
			]},
			{"name": "pouch_l", "bone": "torso", "z": 5, "take": [
				Vector2(194, 220), Vector2(232, 218), Vector2(232, 274), Vector2(198, 274), Vector2(192, 262),
			]},
			# 持弓的右手（画面右）：皮袖上臂 + 护腕 + 手
			{"name": "arm_front", "bone": "arm_front", "z": 5, "under": ["quiver", "head"], "take": [
				Vector2(300, 116), Vector2(322, 116), Vector2(322, 205), Vector2(337, 205),
				Vector2(337, 268), Vector2(345, 268), Vector2(345, 298), Vector2(322, 300),
				Vector2(318, 275), Vector2(300, 272), Vector2(298, 208), Vector2(298, 130),
				Vector2(284, 130), Vector2(283, 205),
			]},
			# 弓拆成弓体和弦两块（同一根骨骼）：弦从上梢斜着压在披风条前面，
			# 弦单独描一条窄带，弓体只认弦右侧的弓臂/握把，这样披风条不会被整片划走
			{"name": "bow_limb", "bone": "bow", "z": 4, "take": [
				Vector2(424, 150), Vector2(428, 166), Vector2(414, 184), Vector2(404, 204),
				Vector2(391, 229), Vector2(379, 254), Vector2(370, 272), Vector2(364, 290),
				Vector2(364, 314), Vector2(348, 316), Vector2(338, 297), Vector2(332, 279),
				Vector2(337, 266), Vector2(343, 257), Vector2(405, 158),
			]},
			{"name": "bow_string", "bone": "bow", "z": 4, "take": [
				Vector2(404, 155), Vector2(414, 164), Vector2(331, 241), Vector2(320, 232),
			]},
			# 披风肩披：盖在左手袖子和躯干肩膀上面，和长披风同一根骨骼（摆动不分家）
			{"name": "cape_sh", "bone": "cape_l", "z": 6, "under": ["head"], "take": [
				Vector2(120, 96), Vector2(200, 96), Vector2(200, 149), Vector2(200, 160),
				Vector2(181, 171), Vector2(166, 182), Vector2(156, 190), Vector2(149, 198),
				Vector2(120, 190),
			]},
			# 兜帽：take 带一圈围巾上的余量，cut 收在帽檐与围巾的交界
			{"name": "head", "bone": "head", "z": 7, "under": ["quiver"], "take": [
				Vector2(175, 0), Vector2(335, 0), Vector2(335, 60), Vector2(325, 100),
				Vector2(305, 125), Vector2(258, 120), Vector2(212, 112), Vector2(178, 90),
				Vector2(172, 70),
			], "cut": [
				Vector2(175, 0), Vector2(335, 0), Vector2(326, 92), Vector2(308, 106),
				Vector2(286, 110), Vector2(263, 98), Vector2(241, 93), Vector2(216, 86),
				Vector2(193, 73),
			]},
			{"name": "quiver", "bone": "torso", "z": 8, "take": [
				Vector2(303, 66), Vector2(337, 70), Vector2(336, 112), Vector2(324, 130),
				Vector2(311, 140), Vector2(297, 134), Vector2(293, 112), Vector2(299, 96),
			]},
		],
	},

	"sister": {
		"image": "res://assets/sprites/anim/sister_idle.png",
		"ref_h": 512,
		"feet": Vector2(221.5, 515),
		"bones": [
			{"name": "root", "parent": "", "at": Vector2(221, 505)},
			{"name": "torso", "parent": "root", "at": Vector2(242, 212)},
			{"name": "head", "parent": "torso", "at": Vector2(238, 98)},
			{"name": "arm_back", "parent": "torso", "at": Vector2(192, 184)},
			{"name": "arm_front", "parent": "torso", "at": Vector2(284, 184)},
			{"name": "lantern", "parent": "arm_front", "at": Vector2(300, 292)},
			{"name": "cape_l", "parent": "torso", "at": Vector2(204, 108)},
			{"name": "cape_r", "parent": "torso", "at": Vector2(292, 118)},
			{"name": "skirt_l", "parent": "root", "at": Vector2(242, 215)},
			{"name": "skirt_r", "parent": "root", "at": Vector2(242, 215)},
			{"name": "thigh_l", "parent": "root", "at": Vector2(200, 300)},
			{"name": "shin_l", "parent": "thigh_l", "at": Vector2(198, 434)},
			{"name": "thigh_r", "parent": "root", "at": Vector2(232, 300)},
			{"name": "shin_r", "parent": "thigh_r", "at": Vector2(234, 434)},
		],
		"parts": [
			# 层级（后→前）：斗篷 < 腿 < 裙 < 躯干 < 灯笼 < 手臂 < 肩部披肩 < 头
			# 腿在裙子后面滑：裙摆完整不动，袜子从裙摆下面探出来
			# 辫子和右肩皮肩带在原图里颜色分不开，不单独拆骨，跟着躯干走
			# 长斗篷：右缘贴着裙子的左边缘走
			{"name": "cape_l", "bone": "cape_l", "z": 0, "under": ["torso", "cape_sh", "skirt_l", "arm_back", "shin_l"], "take": [
				Vector2(80, 200), Vector2(210, 200), Vector2(210, 214), Vector2(204, 214),
				Vector2(203, 240), Vector2(199, 268), Vector2(193, 302), Vector2(186, 328),
				Vector2(176, 350), Vector2(164, 398), Vector2(172, 428), Vector2(168, 446),
				Vector2(150, 452), Vector2(130, 466), Vector2(100, 446), Vector2(88, 400),
				Vector2(80, 340),
			]},
			# 右斗篷：只剩贴着右裙边的一条窄带
			{"name": "cape_r", "bone": "cape_r", "z": 0, "under": ["head", "torso", "arm_front", "lantern", "skirt_r"], "take": [
				Vector2(280, 150), Vector2(318, 150), Vector2(318, 458), Vector2(280, 458),
			]},
			# 袜口向上补一小条同材质（画在裙子后面），腿在裙下平移时不会从裙摆底边漏出背景
			{"name": "leg_l_top", "bone": "shin_l", "z": 1, "uv_rect": Rect2(188, 438, 21, 17), "poly": [
				Vector2(188, 418), Vector2(209, 418), Vector2(209, 435), Vector2(188, 435),
			]},
			{"name": "leg_r_top", "bone": "shin_r", "z": 1, "uv_rect": Rect2(223, 440, 20, 17), "poly": [
				Vector2(223, 418), Vector2(243, 418), Vector2(243, 435), Vector2(223, 435),
			]},
			{"name": "shin_l", "bone": "shin_l", "z": 1, "under": ["skirt_l", "skirt_r"], "take": [
				Vector2(178, 426), Vector2(216, 426), Vector2(216, 515), Vector2(178, 515),
			]},
			{"name": "shin_r", "bone": "shin_r", "z": 1, "under": ["skirt_r"], "take": [
				Vector2(214, 426), Vector2(278, 426), Vector2(278, 515), Vector2(214, 515),
			]},
			# 裙子两半：右半向左多包 30px，盖住摆动时张开的缝
			{"name": "skirt_l", "bone": "skirt_l", "z": 2, "under": ["cape_sh", "arm_back"], "take": [
				Vector2(196, 185), Vector2(242, 185), Vector2(242, 437), Vector2(168, 437),
				Vector2(160, 440), Vector2(162, 400), Vector2(176, 350), Vector2(186, 328),
				Vector2(193, 302), Vector2(199, 268), Vector2(203, 240), Vector2(204, 214),
			]},
			{"name": "skirt_r", "bone": "skirt_r", "z": 2, "under": ["cape_sh", "arm_front", "lantern"], "take": [
				Vector2(212, 185), Vector2(288, 185), Vector2(288, 434), Vector2(212, 436),
			]},
			# 躯干：高领围巾 + 白衬衫 + 右肩皮肩带 + 腰带 + 围裙。take 到腰带下留余量，cut 收在腰带底
			{"name": "torso", "bone": "torso", "z": 3, "under": ["head", "cape_sh", "arm_back", "arm_front", "lantern"], "take": [
				Vector2(188, 76), Vector2(302, 76), Vector2(302, 216), Vector2(286, 216),
				Vector2(286, 378), Vector2(212, 378), Vector2(212, 216), Vector2(188, 216),
			], "cut": [
				Vector2(188, 76), Vector2(302, 76), Vector2(302, 212), Vector2(286, 212),
				Vector2(286, 376), Vector2(212, 376), Vector2(212, 212), Vector2(188, 212),
			]},
			# 裙摆摆动时左下角能甩出十几像素，垫底带要够宽
			{"name": "fill_skirt_cape", "bone": "cape_l", "z": 0, "fill_of": "skirt_l", "host": "cape_l", "uv_off": Vector2(-45, 0), "margin": 18},
			{"name": "fill_arm_back_cape", "bone": "cape_l", "z": 0, "fill_of": "arm_back", "host": "cape_l", "uv_off": Vector2(-22, 70), "margin": 5},
			{"name": "fill_arm_front_skirt", "bone": "skirt_r", "z": 2, "fill_of": "arm_front", "host": "skirt_r", "uv_off": Vector2(-42, 0), "margin": 4},
			{"name": "fill_lantern_skirt", "bone": "skirt_r", "z": 2, "fill_of": "lantern", "host": "skirt_r", "uv_off": Vector2(-52, 0), "margin": 4},
			# 左臂（画面左）：泡泡袖 + 缠绷带的小臂 + 手
			{"name": "arm_back", "bone": "arm_back", "z": 5, "under": ["cape_sh"], "take": [
				Vector2(146, 206), Vector2(192, 206), Vector2(192, 240), Vector2(187, 246),
				Vector2(186, 292), Vector2(188, 310), Vector2(176, 316), Vector2(162, 310),
				Vector2(158, 290), Vector2(158, 250), Vector2(146, 240),
			]},
			# 右上臂补片：原画里被皮肩带盖住。画在躯干后面，举灯时从肩带下探出来接住袖子
			{"name": "arm_r_up", "bone": "arm_front", "z": 2, "uv_rect": Rect2(270, 208, 22, 18), "poly": [
				Vector2(268, 178), Vector2(290, 178), Vector2(290, 212), Vector2(268, 212),
			]},
			# 右臂（画面右）：泡泡袖 + 绷带小臂 + 握着灯环的手
			{"name": "arm_front", "bone": "arm_front", "z": 5, "under": ["head"], "take": [
				Vector2(266, 202), Vector2(299, 202), Vector2(299, 230), Vector2(297, 240),
				Vector2(308, 242), Vector2(308, 274), Vector2(310, 276), Vector2(310, 292),
				Vector2(290, 294), Vector2(283, 282), Vector2(279, 278), Vector2(279, 246),
				Vector2(270, 244), Vector2(266, 230),
			]},
			# 灯笼：枢轴在手心，走路时像钟摆一样滞后摆动
			{"name": "lantern", "bone": "lantern", "z": 4, "under": ["arm_front"], "take": [
				Vector2(282, 294), Vector2(322, 294), Vector2(322, 364), Vector2(282, 364),
			]},
			# 肩部披肩：盖在衬衫和左肩上，和长斗篷同一根骨骼
			{"name": "cape_sh", "bone": "cape_l", "z": 6, "under": ["head"], "take": [
				Vector2(78, 88), Vector2(238, 88), Vector2(238, 118), Vector2(230, 130),
				Vector2(220, 144), Vector2(216, 156), Vector2(210, 172), Vector2(206, 200),
				Vector2(78, 200),
			]},
			# 头：take 带一圈围巾上的余量，cut 收在下巴/发梢
			{"name": "head", "bone": "head", "z": 7, "take": [
				Vector2(175, 0), Vector2(305, 0), Vector2(305, 70), Vector2(290, 108),
				Vector2(262, 118), Vector2(205, 112), Vector2(175, 80),
			], "cut": [
				Vector2(175, 0), Vector2(305, 0), Vector2(305, 60), Vector2(270, 106),
				Vector2(252, 90), Vector2(224, 88), Vector2(202, 80), Vector2(175, 56),
			]},
		],
	},
}
