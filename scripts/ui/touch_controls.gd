class_name TouchControls
extends Control

## 虚拟摇杆：按住屏幕任意处（HUD 按钮之外）出现浮动摇杆，拖动转向，松开归零。
## 触屏设备认手指（ScreenTouch/Drag，同一时间只占第一个空闲手指，另一根手指
## 点技能/暂停按钮互不干扰）；桌面回退鼠标左键拖动（网页鼠标党顺带可用，
## 也方便本地验证）。方向经 world.touch_dir() 进 player，键盘优先级见 player.gd。

const RADIUS := 78.0      # 摇杆底盘半径
const KNOB_R := 32.0      # 摇杆头半径
const DEADZONE := 12.0    # 死区：拖动距离小于此值视为不动
const HINT_R := 46.0      # 闲置提示圈半径

var joy := Vector2.ZERO   # 当前摇杆方向（归一）；ZERO 表示未按

var _anchor := Vector2.ZERO      # 起按点（底盘中心）
var _knob := Vector2.ZERO        # 摇杆头位置
var _finger := -1                # 占用的触屏手指 index（-1 = 空闲）
var _mouse_held := false         # 鼠标左键拖动中（仅非触屏设备）
var _hint_a := 0.0               # 闲置提示圈透明度（0 隐 1 显）


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE


func _process(delta: float) -> void:
	# 兜底自愈：弹层（升级/暂停）打断拖动导致收不到释放事件时，归零摇杆
	if joy != Vector2.ZERO and _finger == -1 and not _mouse_held:
		_set_idle()
	_hint_a = move_toward(_hint_a, 1.0 if joy == Vector2.ZERO else 0.0, delta * 3.0)
	queue_redraw()


## 外部（world/player）读取摇杆方向
func touch_dir() -> Vector2:
	return joy


## 强制复位（暂停/结算等状态切换时可调用；不调用也有 _process 兜底）
func reset() -> void:
	_finger = -1
	_mouse_held = false
	_set_idle()


func _set_idle() -> void:
	joy = Vector2.ZERO
	queue_redraw()


# ------------------------------------------------------------------ 输入
func _gui_input(event: InputEvent) -> void:
	if GameData.is_touch:
		_handle_touch(event)
	else:
		_handle_mouse(event)


func _handle_touch(event: InputEvent) -> void:
	var st := event as InputEventScreenTouch
	if st != null:
		if st.pressed and _finger == -1:
			_finger = st.index
			_start(st.position)
			accept_event()
		elif not st.pressed and st.index == _finger:
			reset()
			accept_event()
		return
	var sd := event as InputEventScreenDrag
	if sd != null and sd.index == _finger:
		_drag(sd.position)
		accept_event()


func _handle_mouse(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed and not _mouse_held:
			_mouse_held = true
			_start(mb.position)
			accept_event()
		elif not mb.pressed and _mouse_held:
			reset()
			accept_event()
		return
	var mm := event as InputEventMouseMotion
	if mm != null and _mouse_held:
		_drag(mm.position)
		accept_event()


func _start(pos: Vector2) -> void:
	_anchor = pos
	_knob = pos
	joy = Vector2.ZERO


func _drag(pos: Vector2) -> void:
	_knob = pos
	var off := _knob - _anchor
	if off.length() > RADIUS:
		_knob = _anchor + off.normalized() * RADIUS
	if off.length() < DEADZONE:
		joy = Vector2.ZERO
	else:
		joy = off.normalized()


# ------------------------------------------------------------------ 绘制
func _draw() -> void:
	var parchment := Color(0.92, 0.86, 0.70)
	if _finger != -1 or _mouse_held:
		# 激活摇杆：底盘 + 指向线 + 摇杆头
		draw_circle(_anchor, RADIUS, Color(parchment, 0.13))
		draw_arc(_anchor, RADIUS, 0.0, TAU, 40, Color(parchment, 0.35), 2.0, true)
		draw_line(_anchor, _knob, Color(parchment, 0.28), 2.0, true)
		draw_circle(_knob, KNOB_R, Color(parchment, 0.5))
		draw_arc(_knob, KNOB_R, 0.0, TAU, 32, Color(1.0, 1.0, 1.0, 0.4), 1.5, true)
	elif GameData.is_touch and _hint_a > 0.01:
		# 闲置提示：左下角淡圈 + 四向点（仅触屏设备显示，教玩家哪里可以按）
		var p := Vector2(122, size.y - 122)
		var a := 0.16 * _hint_a
		draw_arc(p, HINT_R, 0.0, TAU, 40, Color(parchment, a + 0.04), 2.0, true)
		for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			draw_circle(p + d * (HINT_R - 16.0), 5.0, Color(parchment, a))
