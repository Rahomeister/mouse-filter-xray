@tool
extends EditorPlugin

enum FilterOption {
	SHOW_STOP,
	SHOW_PASS,
	SHOW_IGNORE,
	HIDE_INTERACTIVE,
	SHOW_LABELS,
	SHOW_HOVER_TARGET,
}

enum SetFilterAction {
	SELECTED_IGNORE,
	SELECTED_PASS,
	SELECTED_STOP,
	TREE_IGNORE,
	TREE_PASS,
	TREE_STOP,
}

const FILTER_STYLES := {
	Control.MOUSE_FILTER_STOP: {
		"fill": Color(0.95, 0.22, 0.22, 0.22),
		"border": Color(1.0, 0.28, 0.28, 0.92),
		"hover_border": Color(1.0, 0.62, 0.62, 1.0),
		"tag": "STOP",
	},
	Control.MOUSE_FILTER_PASS: {
		"fill": Color(0.96, 0.72, 0.14, 0.18),
		"border": Color(1.0, 0.78, 0.20, 0.90),
		"hover_border": Color(1.0, 0.92, 0.52, 1.0),
		"tag": "PASS",
	},
	Control.MOUSE_FILTER_IGNORE: {
		"fill": Color(0.28, 0.78, 0.42, 0.14),
		"border": Color(0.35, 0.85, 0.48, 0.82),
		"hover_border": Color(0.58, 0.95, 0.68, 1.0),
		"tag": "IGNORE",
	},
}

const SET_FILTER_SPECS := {
	SetFilterAction.SELECTED_IGNORE: {"tree": false, "filter": Control.MOUSE_FILTER_IGNORE, "name": "Ignore"},
	SetFilterAction.SELECTED_PASS: {"tree": false, "filter": Control.MOUSE_FILTER_PASS, "name": "Pass"},
	SetFilterAction.SELECTED_STOP: {"tree": false, "filter": Control.MOUSE_FILTER_STOP, "name": "Stop"},
	SetFilterAction.TREE_IGNORE: {"tree": true, "filter": Control.MOUSE_FILTER_IGNORE, "name": "Ignore"},
	SetFilterAction.TREE_PASS: {"tree": true, "filter": Control.MOUSE_FILTER_PASS, "name": "Pass"},
	SetFilterAction.TREE_STOP: {"tree": true, "filter": Control.MOUSE_FILTER_STOP, "name": "Stop"},
}

const LABEL_BG := Color(0.08, 0.09, 0.11, 0.84)
const LABEL_TEXT := Color(0.96, 0.96, 0.98, 0.98)
const LABEL_FONT_SIZE := 11
const LABEL_PADDING := Vector2(5.0, 2.0)
const LABEL_OFFSET := Vector2(4.0, 4.0)
const MIN_LABEL_BOX_SIZE := 28.0
const BORDER_WIDTH := 1.5
const HOVER_BORDER_WIDTH := 2.5

const HUD_BG := Color(0.07, 0.08, 0.10, 0.90)
const HUD_NEUTRAL_BORDER := Color(0.45, 0.50, 0.58, 0.85)
const HUD_FONT_SIZE := 12
const HUD_PADDING := Vector2(8.0, 4.0)
const HUD_MARGIN := Vector2(12.0, 12.0)

var _enabled: bool = false
var _show_stop: bool = true
var _show_pass: bool = true
var _show_ignore: bool = false
var _hide_interactive: bool = true
var _show_labels: bool = true
var _show_hover_target: bool = true

var _toggle_button: Button
var _filter_menu: MenuButton
var _set_filter_menu: MenuButton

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

	_set_filter_menu = MenuButton.new()
	_set_filter_menu.text = "Set Filter"
	_set_filter_menu.tooltip_text = "Set Control.mouse_filter on selected nodes (Undo/Redo)"
	_set_filter_menu.flat = true
	_setup_set_filter_popup(_set_filter_menu.get_popup())
	_set_filter_menu.about_to_popup.connect(_on_set_filter_about_to_popup)
	add_control_to_container(CONTAINER_CANVAS_EDITOR_MENU, _set_filter_menu)

func _exit_tree() -> void:
	_enabled = false
	set_process(false)

	for control in [_toggle_button, _filter_menu, _set_filter_menu]:
		if is_instance_valid(control):
			remove_control_from_container(CONTAINER_CANVAS_EDITOR_MENU, control)
			control.queue_free()

	_toggle_button = null
	_filter_menu = null
	_set_filter_menu = null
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
	_add_check_option(popup, "Show hover target", FilterOption.SHOW_HOVER_TARGET, _show_hover_target)
	popup.id_pressed.connect(_on_filter_item_pressed)

func _setup_set_filter_popup(popup: PopupMenu) -> void:
	popup.add_item("Selected -> Ignore", SetFilterAction.SELECTED_IGNORE)
	popup.add_item("Selected -> Pass", SetFilterAction.SELECTED_PASS)
	popup.add_item("Selected -> Stop", SetFilterAction.SELECTED_STOP)
	popup.add_separator()
	popup.add_item("Selected + Children -> Ignore", SetFilterAction.TREE_IGNORE)
	popup.add_item("Selected + Children -> Pass", SetFilterAction.TREE_PASS)
	popup.add_item("Selected + Children -> Stop", SetFilterAction.TREE_STOP)
	popup.id_pressed.connect(_on_set_filter_item_pressed)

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
		FilterOption.SHOW_HOVER_TARGET:
			_show_hover_target = checked

	if _enabled:
		update_overlays()

func _on_set_filter_about_to_popup() -> void:
	var popup: PopupMenu = _set_filter_menu.get_popup()
	var has_direct: bool = not _get_selected_controls(false).is_empty()
	var has_tree: bool = not _get_selected_controls(true).is_empty()

	for action_id in SET_FILTER_SPECS:
		var use_tree: bool = SET_FILTER_SPECS[action_id]["tree"]
		popup.set_item_disabled(popup.get_item_index(action_id), not (has_tree if use_tree else has_direct))

func _on_set_filter_item_pressed(id: int) -> void:
	if not SET_FILTER_SPECS.has(id):
		return

	var spec: Dictionary = SET_FILTER_SPECS[id]
	var controls: Array[Control] = _get_selected_controls(spec["tree"])
	if controls.is_empty():
		return

	var target_filter: Control.MouseFilter = spec["filter"]
	var undo_redo: EditorUndoRedoManager = get_undo_redo()
	undo_redo.create_action("Set Mouse Filter to %s (%d)" % [spec["name"], controls.size()])
	for control in controls:
		undo_redo.add_do_property(control, &"mouse_filter", target_filter)
		undo_redo.add_undo_property(control, &"mouse_filter", control.mouse_filter)
	undo_redo.commit_action()
	update_overlays()

func _get_selected_controls(include_children: bool) -> Array[Control]:
	var selection: EditorSelection = EditorInterface.get_selection()
	if selection == null:
		return []

	var result: Array[Control] = []
	for node in selection.get_selected_nodes():
		if include_children:
			_append_controls_recursive(node, result)
		elif node is Control and not result.has(node):
			result.append(node as Control)
	return result

func _append_controls_recursive(node: Node, out: Array[Control]) -> void:
	if node is Control and not out.has(node):
		out.append(node as Control)
	for child in node.get_children():
		_append_controls_recursive(child, out)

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
	var all_controls: Array[Control] = []
	_collect_visible_controls(scene_root, scene_root, all_controls)

	var mouse_pos: Vector2 = viewport_control.get_local_mouse_position()
	var show_hud: bool = _show_hover_target and overlay_rect.has_point(mouse_pos)
	var hovered_control: Control = null
	var hovered_quad := PackedVector2Array()

	if show_hud:
		for i in range(all_controls.size() - 1, -1, -1):
			var candidate: Control = all_controls[i]
			if candidate.mouse_filter != Control.MOUSE_FILTER_STOP and candidate.mouse_filter != Control.MOUSE_FILTER_PASS:
				continue
			var candidate_quad: PackedVector2Array = _compute_overlay_quad(candidate, canvas_to_overlay)
			if not candidate_quad.is_empty() and Geometry2D.is_point_in_polygon(mouse_pos, candidate_quad):
				hovered_control = candidate
				hovered_quad = candidate_quad
				break

	var pending_labels: Array[Dictionary] = []

	for control in all_controls:
		if not _should_display(control):
			continue

		var quad: PackedVector2Array = _compute_overlay_quad(control, canvas_to_overlay)
		if quad.is_empty():
			continue

		var p0: Vector2 = quad[0]
		var p1: Vector2 = quad[1]
		var p2: Vector2 = quad[2]
		var p3: Vector2 = quad[3]
		var bounds := Rect2(p0, Vector2.ZERO).expand(p1).expand(p2).expand(p3)
		if not overlay_rect.intersects(bounds):
			continue

		var style: Dictionary = FILTER_STYLES[control.mouse_filter]
		viewport_control.draw_colored_polygon(quad, style["fill"])
		viewport_control.draw_polyline(PackedVector2Array([p0, p1, p2, p3, p0]), style["border"], BORDER_WIDTH, true)

		if _show_labels and p0.distance_to(p1) >= MIN_LABEL_BOX_SIZE and p0.distance_to(p3) >= MIN_LABEL_BOX_SIZE:
			pending_labels.append({
				"pos": p0 + LABEL_OFFSET,
				"text": "%s [%s]" % [control.name, style["tag"]],
				"accent": style["border"],
			})

	if hovered_control != null:
		var hover_style: Dictionary = FILTER_STYLES[hovered_control.mouse_filter]
		var hover_outline := PackedVector2Array([
			hovered_quad[0], hovered_quad[1], hovered_quad[2], hovered_quad[3], hovered_quad[0],
		])
		viewport_control.draw_polyline(hover_outline, hover_style["hover_border"], HOVER_BORDER_WIDTH, true)

	if pending_labels.is_empty() and not show_hud:
		return

	var font: Font = viewport_control.get_theme_default_font()
	if font == null:
		return

	for item in pending_labels:
		_draw_pill(viewport_control, font, item["pos"], item["text"], LABEL_FONT_SIZE, LABEL_PADDING, LABEL_BG, item["accent"], false)

	if show_hud:
		var hud_text := "Click target: none"
		var hud_accent := HUD_NEUTRAL_BORDER
		if hovered_control != null:
			var style: Dictionary = FILTER_STYLES[hovered_control.mouse_filter]
			hud_text = "Click target: %s [%s]" % [hovered_control.name, style["tag"]]
			hud_accent = style["hover_border"]
		var hud_pos := Vector2(HUD_MARGIN.x, viewport_control.size.y - HUD_MARGIN.y)
		_draw_pill(viewport_control, font, hud_pos, hud_text, HUD_FONT_SIZE, HUD_PADDING, HUD_BG, hud_accent, true)

func _compute_overlay_quad(control: Control, canvas_to_overlay: Transform2D) -> PackedVector2Array:
	var xform: Transform2D = canvas_to_overlay * control.get_global_transform_with_canvas()
	var s: Vector2 = control.size
	var p0: Vector2 = xform * Vector2.ZERO
	var p1: Vector2 = xform * Vector2(s.x, 0.0)
	var p2: Vector2 = xform * s
	var p3: Vector2 = xform * Vector2(0.0, s.y)

	# Guard against degenerate zero-area polygons (e.g. controls with zero scale).
	if absf((p1 - p0).cross(p3 - p0)) < 0.01:
		return PackedVector2Array()
	return PackedVector2Array([p0, p1, p2, p3])

func _collect_visible_controls(node: Node, scene_root: Node, out: Array[Control]) -> void:
	# Skip nested Viewports; their Controls live in a separate coordinate space.
	if node != scene_root and node is Viewport:
		return
	if node is CanvasLayer and not node.visible:
		return
	if node is Control:
		var control := node as Control
		if control.is_visible_in_tree() and control.size.x > 0.0 and control.size.y > 0.0:
			out.append(control)
	for child in node.get_children():
		_collect_visible_controls(child, scene_root, out)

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
	return not (_hide_interactive and _is_interactive_control(control))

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

func _draw_pill(vc: Control, font: Font, anchor: Vector2, text: String, size: int, pad: Vector2, bg: Color, border: Color, from_bottom: bool) -> void:
	var text_size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	var pill_size := Vector2(text_size.x + pad.x * 2.0, text_size.y + pad.y * 2.0)
	var pos := Vector2(anchor.x, anchor.y - pill_size.y) if from_bottom else anchor
	var pill_rect := Rect2(pos, pill_size)
	vc.draw_rect(pill_rect, bg, true)
	vc.draw_rect(pill_rect, border, false, 1.0)
	vc.draw_string(font, Vector2(pos.x + pad.x, pos.y + pad.y + font.get_ascent(size)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, LABEL_TEXT)
