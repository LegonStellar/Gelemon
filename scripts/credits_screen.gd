class_name CreditsScreen
extends Control
## Credits screen (P5-2), shown over the start screen. Lists everything in assets/credits.json
## (via Credits) and Godot's license text (Engine.get_license_text()) in a scrolling panel.
## The screen only emits `closed`; its owner removes it.

## The player pressed X or the ui_cancel action.
signal closed

const PANEL_WIDTH := 640.0
const PANEL_HEIGHT_SHARE := 0.85
const PADDING := 20.0
const GAP := 10
const SCROLL_STEP := 60
const TITLE_FONT_SIZE := 22
const HEADING_FONT_SIZE := 18
const LICENSE_FONT_SIZE := 12
const LICENSE_TITLE := "Godot Engine license"
const THIRD_PARTY_TITLE := "Third-party software in the Godot Engine"

var _close_button: Button
var _scroll: ScrollContainer
var _license_label: RichTextLabel
var _third_party_label: RichTextLabel
var _lines: Array[String] = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Palette.UI_PANEL_ALPHA
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, get_viewport_rect().size.y * PANEL_HEIGHT_SHARE)
	var style := StyleBoxFlat.new()
	style.bg_color = Palette.UI_PANEL
	style.border_color = Palette.OUTLINE
	style.set_border_width_all(int(Palette.OUTLINE_WIDTH))
	style.set_content_margin_all(PADDING)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", GAP)
	panel.add_child(box)

	var header := HBoxContainer.new()
	box.add_child(header)
	var title := _label("Credits", Palette.UI_ACCENT, TITLE_FONT_SIZE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_close_button = Button.new()
	_close_button.text = "X"
	_close_button.tooltip_text = "Close (Esc)"
	_close_button.pressed.connect(func() -> void: closed.emit())
	header.add_child(_close_button)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(_scroll)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", GAP)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(content)

	for section: Dictionary in Credits.sections(Credits.load_data()):
		content.add_child(_label(section["title"], Palette.UI_ACCENT, HEADING_FONT_SIZE))
		for line: String in section["lines"]:
			_lines.append(line)
			content.add_child(_wrapped(line, Palette.UI_TEXT, -1))
	content.add_child(_label(LICENSE_TITLE, Palette.UI_ACCENT, HEADING_FONT_SIZE))
	_license_label = _long_text(license_text())
	content.add_child(_license_label)
	content.add_child(_label(THIRD_PARTY_TITLE, Palette.UI_ACCENT, HEADING_FONT_SIZE))
	_third_party_label = _long_text(third_party_text())
	content.add_child(_third_party_label)
	# Keep keyboard focus inside the panel: the X button is its own neighbour in every direction.
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		_close_button.set_focus_neighbor(side, NodePath("."))
	_close_button.focus_next = NodePath(".")
	_close_button.focus_previous = NodePath(".")
	_close_button.grab_focus()


## Godot's own license text, as the engine reports it: its copyright holders, then the MIT
## license it is released under.
static func license_text() -> String:
	return Engine.get_license_text()


## Notices of the third-party parts built into the engine (FreeType, ENet, ...), then the
## full text of each license they use, from Engine.get_copyright_info() and get_license_info().
static func third_party_text() -> String:
	var text := ""
	for component: Dictionary in Engine.get_copyright_info():
		text += "%s\n" % component.get("name", "?")
		for part: Dictionary in component.get("parts", []):
			text += "  %s\n    (c) %s\n    License: %s\n" % [
					", ".join(PackedStringArray(part.get("files", []))),
					"; ".join(PackedStringArray(part.get("copyright", []))),
					part.get("license", "?")]
		text += "\n"
	var licenses: Dictionary = Engine.get_license_info()
	for license_name: String in licenses:
		text += "%s\n%s\n\n" % [license_name, licenses[license_name]]
	return text


## The label holding the third-party notices.
func third_party_label() -> RichTextLabel:
	return _third_party_label


## The credit lines shown (not counting the license).
func credit_lines() -> Array[String]:
	return _lines


## The label holding Godot's license text.
func license_label() -> RichTextLabel:
	return _license_label


## The X button.
func close_button() -> Button:
	return _close_button


func _input(event: InputEvent) -> void:
	var step: int = 0
	if event.is_action_pressed(&"ui_down"):
		step = SCROLL_STEP
	elif event.is_action_pressed(&"ui_up"):
		step = -SCROLL_STEP
	elif event.is_action_pressed(&"ui_page_down"):
		step = int(_scroll.size.y)
	elif event.is_action_pressed(&"ui_page_up"):
		step = -int(_scroll.size.y)
	if step != 0:
		_scroll.scroll_vertical += step
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		closed.emit()
		get_viewport().set_input_as_handled()


func _label(text: String, color: Color, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", font_size)
	return label


func _wrapped(text: String, color: Color, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.custom_minimum_size.x = PANEL_WIDTH - PADDING * 4.0
	label.add_theme_color_override("font_color", color)
	if font_size > 0:
		label.add_theme_font_size_override("font_size", font_size)
	return label


## Long plain text in a RichTextLabel, laid out on a thread so opening the screen does not stall.
func _long_text(text: String) -> RichTextLabel:
	var label := RichTextLabel.new()
	label.bbcode_enabled = false
	label.fit_content = true
	label.scroll_active = false
	label.threaded = true
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.custom_minimum_size.x = PANEL_WIDTH - PADDING * 4.0
	label.add_theme_color_override("default_color", Palette.UI_TEXT_DIM)
	label.add_theme_font_size_override("normal_font_size", LICENSE_FONT_SIZE)
	label.text = text
	return label
