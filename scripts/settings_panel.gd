class_name SettingsPanel
extends Control
## Settings panel (P3-5), shown over the start screen, the arena or the skill tree. It dims
## the screen behind it and holds the volume slider and "Save and return to main menu".
## The volume is applied and stored as soon as it changes. The panel only emits signals; its
## owner (StartScreen or Main) decides what closing and returning mean there.

## The player pressed X or the ui_cancel action.
signal closed
## The player pressed "Save and return to main menu" (settings are already saved).
signal return_to_menu_requested

const PANEL_WIDTH := 360.0
const PADDING := 20.0
const GAP := 10
const TITLE_FONT_SIZE := 22
## Slider step for the volume, as a fraction of full volume.
const VOLUME_STEP := 0.05
## Width of the slider names, so the three sliders line up.
const NAME_WIDTH := 110.0

## Settings file for the volume. Tests point it at a scratch file. Set before adding the panel.
var settings_path: String = Settings.SETTINGS_PATH

var _volume_slider: HSlider
var _volume_label: Label
var _music_slider: HSlider
var _sfx_slider: HSlider
## Percentage label of each slider, by bus name.
var _labels: Dictionary = {}
var _close_button: Button
var _return_button: Button
var _error_label: Label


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
	panel.custom_minimum_size.x = PANEL_WIDTH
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
	var title := _label("Settings", Palette.UI_ACCENT)
	title.add_theme_font_size_override("font_size", TITLE_FONT_SIZE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_close_button = Button.new()
	_close_button.text = "X"
	_close_button.tooltip_text = "Close (Esc)"
	_close_button.pressed.connect(func() -> void: closed.emit())
	header.add_child(_close_button)

	_volume_slider = _add_volume_row(box, "Volume", Settings.MASTER_NAME)
	_volume_label = _labels[Settings.MASTER_NAME]
	_music_slider = _add_volume_row(box, "Music", Settings.MUSIC_BUS_NAME)
	_sfx_slider = _add_volume_row(box, "Sound effects", Settings.SFX_BUS_NAME)

	_return_button = Button.new()
	_return_button.text = "Save and return to main menu"
	_return_button.pressed.connect(save_and_return)
	box.add_child(_return_button)
	_error_label = _label("", Palette.UI_BAD)
	_error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error_label.custom_minimum_size.x = PANEL_WIDTH
	_error_label.visible = false
	box.add_child(_error_label)


## Sets, applies and stores the master volume (0 to 1).
func set_volume(volume: float) -> void:
	_set_bus_volume(Settings.MASTER_NAME, volume)


## Sets, applies and stores the music volume (0 to 1).
func set_music_volume(volume: float) -> void:
	_set_bus_volume(Settings.MUSIC_BUS_NAME, volume)


## Sets, applies and stores the sound effects volume (0 to 1).
func set_sfx_volume(volume: float) -> void:
	_set_bus_volume(Settings.SFX_BUS_NAME, volume)


## The music volume the slider shows (0 to 1).
func music_volume() -> float:
	return _music_slider.value


## The sound effects volume the slider shows (0 to 1).
func sfx_volume() -> float:
	return _sfx_slider.value


func _add_volume_row(box: VBoxContainer, title: String, bus: StringName) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", GAP)
	box.add_child(row)
	var name_label := _label(title, Palette.UI_TEXT)
	name_label.custom_minimum_size.x = NAME_WIDTH
	row.add_child(name_label)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = VOLUME_STEP
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	var percent := _label("", Palette.UI_TEXT)
	row.add_child(percent)
	_labels[bus] = percent
	slider.set_value_no_signal(Settings.load_bus_volume(bus, settings_path))
	_update_label(bus, slider)
	slider.value_changed.connect(func(v: float) -> void: _set_bus_volume(bus, v))
	return slider


func _slider_for(bus: StringName) -> HSlider:
	match bus:
		Settings.MUSIC_BUS_NAME:
			return _music_slider
		Settings.SFX_BUS_NAME:
			return _sfx_slider
	return _volume_slider


func _set_bus_volume(bus: StringName, volume: float) -> void:
	var v := clampf(volume, 0.0, 1.0)
	Settings.apply_bus_volume(bus, v)
	Settings.save_bus_volume(bus, v, settings_path)
	var slider := _slider_for(bus)
	slider.set_value_no_signal(v)
	_update_label(bus, slider)


## Shows a problem (e.g. the game could not be saved) at the bottom of the panel.
func show_error(text: String) -> void:
	_error_label.text = text
	_error_label.visible = text != ""


## The problem shown at the bottom of the panel, or "".
func error_text() -> String:
	return _error_label.text if _error_label.visible else ""


## The volume the slider shows (0 to 1).
func volume() -> float:
	return _volume_slider.value


## Saves the settings and asks the owner to return to the main menu.
func save_and_return() -> void:
	Settings.save_volume(volume(), settings_path)
	Settings.save_bus_volume(Settings.MUSIC_BUS_NAME, music_volume(), settings_path)
	Settings.save_bus_volume(Settings.SFX_BUS_NAME, sfx_volume(), settings_path)
	return_to_menu_requested.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		closed.emit()
		get_viewport().set_input_as_handled()


func _update_label(bus: StringName, slider: HSlider) -> void:
	(_labels[bus] as Label).text = "%d %%" % roundi(slider.value * 100.0)


func _label(text: String, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", color)
	return label
