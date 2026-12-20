extends GdUnitTestSuite
## Credits generation (Credits), CREDITS.md in step with credits.json, and the credits screen (P5-2).


func test_markdown_lists_engine_tools_and_assets() -> void:
	var data := {
		"engine": {"title": "Godot Engine", "license": "MIT", "source": "https://godotengine.org/license"},
		"tools": [{"title": "GdUnit4", "author": "Someone", "license": "MIT", "source": "https://example.com/t"}],
		"assets": [{"file": "assets/third_party/a/click.ogg", "title": "Click 1", "author": "Kenney",
				"source": "https://kenney.nl", "license": "CC0 1.0", "changes": "trimmed"}],
	}
	var md := Credits.markdown(data)
	assert_str(md).contains("- Godot Engine, MIT license. https://godotengine.org/license")
	assert_str(md).contains("- GdUnit4 by Someone, MIT license. https://example.com/t")
	assert_str(md).contains("- Click 1 by Kenney, CC0 1.0 license, changes: trimmed. https://kenney.nl")


func test_markdown_says_none_without_assets() -> void:
	var md := Credits.markdown({"engine": {"title": "Godot Engine", "license": "MIT"}, "assets": []})
	assert_str(md).contains("None yet.")


func test_credits_md_is_up_to_date() -> void:
	var expected := Credits.markdown(Credits.load_json())
	var actual := FileAccess.get_file_as_string("res://CREDITS.md")
	assert_str(actual).override_failure_message("CREDITS.md is stale: run tools/generate_credits.gd").is_equal(expected)


func test_screen_shows_credits_and_godot_license() -> void:
	var screen: CreditsScreen = auto_free(load("res://scenes/credits/credits_screen.tscn").instantiate())
	add_child(screen)
	await await_idle_frame()
	assert_str(Engine.get_license_text()).is_not_empty()
	assert_str(screen.license_label().text).is_equal(Engine.get_license_text())
	var shown := "\n".join(screen.credit_lines())
	assert_str(shown).contains("Godot Engine")
	assert_str(shown).contains("GdUnit4")


func test_screen_emits_closed() -> void:
	var screen: CreditsScreen = auto_free(load("res://scenes/credits/credits_screen.tscn").instantiate())
	add_child(screen)
	await await_idle_frame()
	var monitor := monitor_signals(screen)
	screen.close_button().pressed.emit()
	await assert_signal(monitor).is_emitted("closed")


func test_start_screen_opens_and_closes_credits() -> void:
	var start: StartScreen = auto_free(load("res://scenes/start/start_screen.tscn").instantiate())
	add_child(start)
	await await_idle_frame()
	start._credits_button.pressed.emit()
	assert_object(start.credits_screen()).is_not_null()
	start.credits_screen().closed.emit()
	await await_idle_frame()
	assert_object(start.credits_screen()).is_null()


func test_baked_credits_match_json() -> void:
	assert_dict(Credits.load_data()).is_not_empty()
	assert_dict(Credits.load_data()).override_failure_message("credits_data.gd is stale: run tools/generate_credits.gd").is_equal(Credits.load_json())


func test_screen_shows_third_party_notices() -> void:
	var screen: CreditsScreen = auto_free(load("res://scenes/credits/credits_screen.tscn").instantiate())
	add_child(screen)
	await await_idle_frame()
	var info: Array[Dictionary] = Engine.get_copyright_info()
	assert_int(info.size()).is_greater(0)
	assert_str(screen.third_party_label().text).contains(str(info[0]["name"]))
	assert_str(screen.third_party_label().text).contains("FreeType")


func test_credits_focus_moves_in_and_back() -> void:
	var start: StartScreen = auto_free(load("res://scenes/start/start_screen.tscn").instantiate())
	add_child(start)
	await await_idle_frame()
	start._credits_button.pressed.emit()
	await await_idle_frame()
	var focus := start.get_viewport().gui_get_focus_owner()
	assert_bool(focus != null and start.credits_screen().is_ancestor_of(focus)).is_true()
	start.credits_screen().closed.emit()
	await await_idle_frame()
	assert_object(start.get_viewport().gui_get_focus_owner()).is_same(start._credits_button)
