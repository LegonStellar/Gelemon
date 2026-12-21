class_name HintBanner
extends PanelContainer
## One first-time hint (P5-3): a small panel at the bottom centre. It ignores the mouse, so
## the game stays playable under it, and fades out after SHOW_TIME or when `dismiss` is called.

signal dismissed

const SHOW_TIME := 10.0
const FADE_TIME := 0.4
const FONT_SIZE := 15
const PADDING := 12
const MAX_WIDTH := 560.0
const BOTTOM_MARGIN := 70.0

var _label: Label
var _done: bool = false


func _init(text: String = "") -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Palette.UI_PANEL
	style.border_color = Palette.UI_ACCENT
	style.set_border_width_all(int(Palette.OUTLINE_WIDTH))
	style.set_content_margin_all(PADDING)
	add_theme_stylebox_override("panel", style)
	_label = Label.new()
	_label.text = text
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size.x = MAX_WIDTH
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("font_size", FONT_SIZE)
	_label.add_theme_color_override("font_color", Palette.UI_TEXT)
	add_child(_label)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, int(BOTTOM_MARGIN))
	var timer := get_tree().create_timer(SHOW_TIME)
	timer.timeout.connect(dismiss)


## The hint text shown.
func text() -> String:
	return _label.text


## Fades the banner out and frees it; `dismissed` is emitted when the fade is over.
## Safe to call more than once.
func dismiss() -> void:
	if _done or not is_inside_tree():
		return
	_done = true
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, FADE_TIME)
	tween.tween_callback(func() -> void:
		dismissed.emit()
		queue_free())
