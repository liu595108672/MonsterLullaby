class_name SkeletonRigs
extends RefCounted

## 骨骼纸偶的切块数据（铁皮骑士 / 紫电妖姬）。
## 坐标一律是原图像素坐标（y 向下），运行时由 SkeletonActor 整体缩放到 body_h。
## bones: at = 骨骼枢轴（原图像素坐标）；parent 决定父子链（列表里先父后子）。
## parts: poly = 多边形顶点（原图像素坐标）；bone = 所绑骨骼（缺省 = 静态不绑）；
##        color = 无纹理纯色垫底块（补洞用）；z = 绘制层（越大越靠前）。
## 切块原则：可见轮廓紧贴部件，关节处允许少量重叠；被遮挡的区域用同色垫底块补。

const RIGS := {
	"knight": {
		"image": "res://assets/sprites/anim/knight_idle.png",
		"ref_h": 512.0,
		"feet": Vector2(300.5, 590.0),
		"bones": [
			{"name": "root", "parent": "", "at": Vector2(290, 578)},
			{"name": "body", "parent": "root", "at": Vector2(282, 432)},
			{"name": "head", "parent": "body", "at": Vector2(292, 255)},
			{"name": "arm_front", "parent": "body", "at": Vector2(394, 282)},
			{"name": "arm_back", "parent": "body", "at": Vector2(186, 280)},
			{"name": "cape_l", "parent": "body", "at": Vector2(200, 340)},
			{"name": "cape_r", "parent": "body", "at": Vector2(410, 300)},
			{"name": "leg_front", "parent": "root", "at": Vector2(338, 452)},
			{"name": "leg_back", "parent": "root", "at": Vector2(232, 452)},
		],
		"parts": [
			# ---- 披风两翼（最底层）
			{"bone": "cape_l", "z": 0, "poly": [
				Vector2(118, 398), Vector2(188, 360), Vector2(204, 410), Vector2(198, 470),
				Vector2(188, 508), Vector2(160, 528), Vector2(135, 528), Vector2(112, 500), Vector2(106, 448),
			]},
			{"bone": "cape_r", "z": 0, "poly": [
				Vector2(398, 212), Vector2(444, 214), Vector2(474, 258), Vector2(494, 330),
				Vector2(502, 415), Vector2(497, 492), Vector2(470, 530), Vector2(442, 524),
				Vector2(414, 520), Vector2(403, 482), Vector2(394, 446), Vector2(412, 436),
				Vector2(430, 428), Vector2(436, 400), Vector2(438, 330),
				Vector2(424, 270), Vector2(402, 240),
			]},
			# ---- 垫底：手臂/腿移开后不留透明洞（必须收在肢体轮廓内，别露边）
			# 用错位 UV 采样本图干净的水彩区域（披风红 / 胸甲金），别再平涂色块
			{"bone": "body", "z": 1, "uv_off": Vector2(290, 30), "poly": [
				Vector2(144, 306), Vector2(196, 300), Vector2(192, 345), Vector2(188, 385),
				Vector2(190, 428), Vector2(182, 440), Vector2(146, 442), Vector2(138, 425),
				Vector2(140, 360), Vector2(146, 318),
			]},
			{"bone": "body", "z": 1, "uv_off": Vector2(55, 70), "poly": [
				Vector2(372, 302), Vector2(432, 296), Vector2(436, 350), Vector2(438, 402),
				Vector2(430, 424), Vector2(374, 428),
			]},
			# 胸口垫底：剑被抬起后露出，填充躯干上切掉的剑形缺口。
			# 以缺口左边界 x=300 为镜轴做镜像采样（接缝纹理连续），右缘伸到臂后补空隙
			{"bone": "body", "z": 2, "uv_mirror_x": 300.0, "poly": [
				Vector2(294, 318), Vector2(392, 288), Vector2(396, 420), Vector2(380, 470),
				Vector2(358, 492), Vector2(300, 492), Vector2(300, 420), Vector2(292, 370),
			]},
			{"bone": "body", "z": 1, "color": Color("3b3029"), "poly": [
				Vector2(185, 440), Vector2(400, 440), Vector2(410, 520), Vector2(395, 560),
				Vector2(295, 570), Vector2(200, 560), Vector2(180, 520),
			]},
			# ---- 腿
			{"bone": "leg_back", "z": 2, "poly": [
				Vector2(200, 452), Vector2(290, 450), Vector2(295, 520), Vector2(298, 560),
				Vector2(295, 578), Vector2(190, 578), Vector2(170, 558), Vector2(185, 520), Vector2(188, 480),
			]},
			{"bone": "leg_front", "z": 2, "poly": [
				Vector2(300, 448), Vector2(336, 442), Vector2(344, 465), Vector2(355, 490),
				Vector2(366, 515), Vector2(378, 545), Vector2(392, 578), Vector2(300, 580),
				Vector2(288, 555), Vector2(295, 520), Vector2(295, 480),
			]},
			# ---- 躯干（围巾 + 胸甲 + 腰甲 + 锁子甲裙；沿剑轮廓切缺口，剑由 arm_front 盖住）
			{"bone": "body", "z": 3, "poly": [
				Vector2(188, 260), Vector2(215, 215), Vector2(290, 198), Vector2(360, 205),
				Vector2(405, 232), Vector2(415, 260), Vector2(400, 285), Vector2(362, 300),
				Vector2(356, 330), Vector2(318, 326), Vector2(302, 340), Vector2(298, 372),
				Vector2(305, 402), Vector2(322, 405), Vector2(359, 490), Vector2(260, 492),
				Vector2(200, 470), Vector2(168, 440), Vector2(160, 395), Vector2(172, 340),
			]},
			# ---- 头盔
			{"bone": "head", "z": 4, "poly": [
				Vector2(205, 250), Vector2(210, 150), Vector2(235, 100), Vector2(283, 76),
				Vector2(335, 84), Vector2(378, 112), Vector2(398, 165), Vector2(402, 240),
				Vector2(380, 262), Vector2(300, 268), Vector2(225, 262),
			]},
			# ---- 左臂（画面左，垂手）
			{"bone": "arm_back", "z": 4, "poly": [
				Vector2(128, 248), Vector2(200, 236), Vector2(212, 290), Vector2(200, 310),
				Vector2(192, 340), Vector2(190, 380), Vector2(194, 420), Vector2(185, 445),
				Vector2(140, 450), Vector2(120, 430), Vector2(125, 360), Vector2(132, 310),
			]},
			# ---- 右臂 + 长剑（画面右，持剑）
			{"bone": "arm_front", "z": 5, "poly": [
				Vector2(335, 232), Vector2(424, 236), Vector2(438, 290), Vector2(444, 350),
				Vector2(446, 405), Vector2(438, 432), Vector2(418, 440), Vector2(412, 566),
				Vector2(394, 572), Vector2(322, 405), Vector2(305, 402), Vector2(298, 372),
				Vector2(302, 340), Vector2(318, 326), Vector2(356, 330), Vector2(360, 300),
				Vector2(338, 285),
			]},
		],
	},
	"dancer": {
		"image": "res://assets/sprites/anim/dancer_idle.png",
		"ref_h": 512.0,
		"feet": Vector2(226.5, 576.0),
		"bones": [
			{"name": "root", "parent": "", "at": Vector2(240, 560)},
			{"name": "torso", "parent": "root", "at": Vector2(238, 330)},
			{"name": "head", "parent": "torso", "at": Vector2(236, 165)},
			{"name": "arm_l", "parent": "torso", "at": Vector2(205, 185)},
			{"name": "arm_r", "parent": "torso", "at": Vector2(290, 195)},
			{"name": "skirt_l", "parent": "root", "at": Vector2(222, 330)},
			{"name": "skirt_r", "parent": "root", "at": Vector2(258, 330)},
			{"name": "leg", "parent": "root", "at": Vector2(235, 340)},
		],
		"parts": [
			# ---- 裙摆左 / 右（含半透薄纱）
			{"bone": "skirt_l", "z": 0, "poly": [
				Vector2(140, 235), Vector2(215, 222), Vector2(230, 290), Vector2(232, 360),
				Vector2(230, 430), Vector2(215, 490), Vector2(195, 520), Vector2(165, 525),
				Vector2(140, 505), Vector2(120, 470), Vector2(108, 420), Vector2(112, 360),
				Vector2(122, 300),
			]},
			{"bone": "skirt_r", "z": 0, "poly": [
				Vector2(210, 222), Vector2(295, 232), Vector2(330, 290), Vector2(348, 350),
				Vector2(356, 420), Vector2(350, 480), Vector2(325, 515), Vector2(295, 522),
				Vector2(268, 500), Vector2(258, 450), Vector2(246, 390), Vector2(236, 330),
				Vector2(224, 280),
			]},
			# ---- 腿 + 足（前侧可见的腿与双足）
			{"bone": "leg", "z": 1, "poly": [
				Vector2(206, 300), Vector2(255, 296), Vector2(262, 350), Vector2(262, 420),
				Vector2(262, 470), Vector2(300, 520), Vector2(302, 576), Vector2(250, 578),
				Vector2(225, 560), Vector2(200, 570), Vector2(190, 556), Vector2(205, 540),
				Vector2(212, 522), Vector2(208, 470), Vector2(210, 400), Vector2(206, 350),
			]},
			# ---- 躯干（露背 + 胸衣）
			{"bone": "torso", "z": 2, "poly": [
				Vector2(188, 290), Vector2(186, 205), Vector2(194, 172), Vector2(214, 152),
				Vector2(250, 146), Vector2(292, 155), Vector2(305, 190), Vector2(305, 240),
				Vector2(310, 290), Vector2(296, 330), Vector2(262, 342), Vector2(225, 336),
				Vector2(200, 320),
			]},
			# ---- 抬起的手（画面左，托光）
			{"bone": "arm_l", "z": 3, "poly": [
				Vector2(110, 152), Vector2(150, 140), Vector2(180, 160), Vector2(203, 200),
				Vector2(205, 245), Vector2(196, 268), Vector2(165, 262), Vector2(142, 250),
				Vector2(150, 215), Vector2(128, 205), Vector2(108, 178),
			]},
			# ---- 垂下的手（画面右）
			{"bone": "arm_r", "z": 3, "poly": [
				Vector2(275, 180), Vector2(305, 175), Vector2(318, 220), Vector2(332, 270),
				Vector2(338, 310), Vector2(322, 335), Vector2(300, 330), Vector2(298, 290),
				Vector2(290, 240), Vector2(278, 210),
			]},
			# ---- 头 + 发
			{"bone": "head", "z": 4, "poly": [
				Vector2(172, 115), Vector2(190, 72), Vector2(230, 55), Vector2(270, 62),
				Vector2(295, 88), Vector2(300, 125), Vector2(285, 155), Vector2(250, 170),
				Vector2(225, 170), Vector2(195, 150),
			]},
		],
	},
}
