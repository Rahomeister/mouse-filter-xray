@tool
extends EditorPlugin

enum FilterOption {
	SHOW_STOP,
	SHOW_PASS,
	SHOW_IGNORE,
	HIDE_INTERACTIVE,
	SHOW_LABELS,
}

const FILTER_STYLES := {
	Control.MOUSE_FILTER_STOP: {
		"fill": Color(0.95, 0.22, 0.22, 0.22),
		"border": Color(1.0, 0.28, 0.28, 0.92),
		"tag": "STOP",
	},
	Control.MOUSE_FILTER_PASS: {
		"fill": Color(0.96, 0.72, 0.14, 0.18),
		"border": Color(1.0, 0.78, 0.20, 0.90),
		"tag": "PASS",
	},
	Control.MOUSE_FILTER_IGNORE: {
		"fill": Color(0.28, 0.78, 0.42, 0.14),
		"border": Color(0.35, 0.85, 0.48, 0.82),
		"tag": "IGNORE",
	},
}

const LABEL_BG := Color(0.08, 0.09, 0.11, 0.84)
const LABEL_TEXT := Color(0.96, 0.96, 0.98, 0.98)
const LABEL_FONT_SIZE := 11
const LABEL_PADDING := Vector2(5.0, 2.0)
const LABEL_OFFSET := Vector2(4.0, 4.0)
const MIN_LABEL_BOX_SIZE := 28.0
const BORDER_WIDTH := 1.5

var _enabled: bool = false
var _show_stop: bool = true
var _show_pass: bool = true
var _show_ignore: bool = false
var _hide_interactive: bool = true
var _show_labels: bool = true

var _toggle_button: Button
var _filter_menu: MenuButton


func _enter_tree() -> void:
	set_process(false)
	set_force_draw_over_forwarding_enabled()

	_toggle_button = Button.new()
	_toggle_button.text = "Mouse X-Ray"
	_toggle_button.tooltip_text = "Toggle Control.mouse_filter overlay in the 2D viewport"
	_toggle_button.toggle_mode = true
	_toggle_button.flat = true
	_toggle_button.toggled.connect(_on_toggle_toggled)
	add_control_to_container(CONTAINER_CANVAS_EDITOR_MENU, _toggle_button)

	_filter_menu = MenuButton.new()
	_filter_menu.text = "Filters"
	_filter_menu.tooltip_text = "Configure Mouse Filter X-Ray visibility options"
	_filter_menu.flat = true
	_setup_filter_popup(_filter_menu.get_popup())
	add_control_to_container(CONTAINER_CANVAS_EDITOR_MENU, _filter_menu)


func _exit_tree() -> void:
	_enabled = false
	set_process(false)

	if is_instance_valid(_toggle_button):
		remove_control_from_container(CONTAINER_CANVAS_EDITOR_MENU, _toggle_button)
		_toggle_button.queue_free()
		_toggle_button = null

	if is_instance_valid(_filter_menu):
		remove_control_from_container(CONTAINER_CANVAS_EDITOR_MENU, _filter_menu)
		_filter_menu.queue_free()
		_filter_menu = null

	update_overlays()


func _process(_delta: float) -> void:
	update_overlays()


func _setup_filter_popup(popup: PopupMenu) -> void:
	popup.hide_on_checkable_item_selection = false
	_add_check_option(popup, "Show STOP", FilterOption.SHOW_STOP, _show_stop)
	_add_check_option(popup, "Show PASS", FilterOption.SHOW_PASS, _show_pass)
	_add_check_option(popup, "Show IGNORE", FilterOption.SHOW_IGNORE, _show_ignore)
	popup.add_separator()
	_add_check_option(popup, "Hide interactive controls", FilterOption.HIDE_INTERACTIVE, _hide_interactive)
	_add_check_option(popup, "Show labels", FilterOption.SHOW_LABELS, _show_labels)
	popup.id_pressed.connect(_on_filter_item_pressed)


func _add_check_option(popup: PopupMenu, label: String, id: int, checked: bool) -> void:
	popup.add_check_item(label, id)
	popup.set_item_checked(popup.get_item_index(id), checked)


func _on_toggle_toggled(toggled_on: bool) -> void:
	_enabled = toggled_on
	set_process(_enabled)
	update_overlays()


func _on_filter_item_pressed(id: int) -> void:
	var popup: PopupMenu = _filter_menu.get_popup()
	var idx: int = popup.get_item_index(id)
	var checked: bool = not popup.is_item_checked(idx)
	popup.set_item_checked(idx, checked)

	match id:
		FilterOption.SHOW_STOP:
			_show_stop = checked
		FilterOption.SHOW_PASS:
			_show_pass = checked
		FilterOption.SHOW_IGNORE:
			_show_ignore = checked
		FilterOption.HIDE_INTERACTIVE:
			_hide_interactive = checked
		FilterOption.SHOW_LABELS:
			_show_labels = checked

	if _enabled:
		update_overlays()


func _forward_canvas_force_draw_over_viewport(viewport_control: Control) -> void:
	if not _enabled:
		return

	var scene_root: Node = EditorInterface.get_edited_scene_root()
	var viewport_2d: SubViewport = EditorInterface.get_editor_viewport_2d()
	if scene_root == null or viewport_2d == null:
		return

	# Editor 2D pan/zoom lives on the SubViewport's global_canvas_transform.
	var canvas_to_overlay: Transform2D = viewport_2d.global_canvas_transform
	var overlay_rect := Rect2(Vector2.ZERO, viewport_control.size)
	var controls: Array[Control] = []
	_collect_controls(scene_root, scene_root, controls)

	var pending_labels: Array[Dictionary] = []

	for control in controls:
		var xform: Transform2D = canvas_to_overlay * control.get_global_transform_with_canvas()
		var s: Vector2 = control.size
		var p0: Vector2 = xform * Vector2.ZERO
		var p1: Vector2 = xform * Vector2(s.x, 0.0)
		var p2: Vector2 = xform * s
		var p3: Vector2 = xform * Vector2(0.0, s.y)

		# Guard against degenerate zero-area polygons (e.g. controls with zero scale).
		if absf((p1 - p0).cross(p3 - p0)) < 0.01:
			continue

		var bounds := Rect2(p0, Vector2.ZERO).expand(p1).expand(p2).expand(p3)
		if not overlay_rect.intersects(bounds):
			continue

		var style: Dictionary = FILTER_STYLES[control.mouse_filter]
		var quad := PackedVector2Array([p0, p1, p2, p3])
		var outline := PackedVector2Array([p0, p1, p2, p3, p0])
		viewport_control.draw_colored_polygon(quad, style["fill"])
		viewport_control.draw_polyline(outline, style["border"], BORDER_WIDTH, true)

		if _show_labels:
			if p0.distance_to(p1) >= MIN_LABEL_BOX_SIZE and p0.distance_to(p3) >= MIN_LABEL_BOX_SIZE:
				pending_labels.append({
					"pos": p0 + LABEL_OFFSET,
					"text": "%s [%s]" % [control.name, style["tag"]],
					"accent": style["border"],
				})

	if pending_labels.is_empty():
		return

	var font: Font = viewport_control.get_theme_default_font()
	if font == null:
		return

	for item in pending_labels:
		_draw_label_pill(viewport_control, font, item["pos"], item["text"], item["accent"])


func _collect_controls(node: Node, scene_root: Node, out: Array[Control]) -> void:
	# Skip nested Viewports; their Controls live in a separate coordinate space.
	if node != scene_root and node is Viewport:
		return

	if node is CanvasLayer and not node.visible:
		return

	if node is Control:
		var control := node as Control
		if control.is_visible_in_tree() and control.size.x > 0.0 and control.size.y > 0.0:
			if _should_display(control):
				out.append(control)

	for child in node.get_children():
		_collect_controls(child, scene_root, out)


func _should_display(control: Control) -> bool:
	match control.mouse_filter:
		Control.MOUSE_FILTER_STOP:
			if not _show_stop:
				return false
		Control.MOUSE_FILTER_PASS:
			if not _show_pass:
				return false
		Control.MOUSE_FILTER_IGNORE:
			if not _show_ignore:
				return false
		_:
			return false

	if _hide_interactive and _is_interactive_control(control):
		return false

	return true


func _is_interactive_control(control: Control) -> bool:
	return (
		control is BaseButton
		or control is LineEdit
		or control is TextEdit
		or control is SpinBox
		or control is Range
		or control is ItemList
		or control is Tree
		or control is TabBar
		or control is MenuBar
		or control is ColorPickerButton
	)


func _draw_label_pill(viewport_control: Control, font: Font, pos: Vector2, text: String, accent: Color) -> void:
	var text_size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE)
	var pill_size := Vector2(text_size.x + LABEL_PADDING.x * 2.0, text_size.y + LABEL_PADDING.y * 2.0)
	var pill_rect := Rect2(pos, pill_size)

	viewport_control.draw_rect(pill_rect, LABEL_BG, true)
	viewport_control.draw_rect(pill_rect, accent, false, 1.0)

	var text_pos := Vector2(pos.x + LABEL_PADDING.x, pos.y + LABEL_PADDING.y + font.get_ascent(LABEL_FONT_SIZE))
	viewport_control.draw_string(font, text_pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE, LABEL_TEXT)
