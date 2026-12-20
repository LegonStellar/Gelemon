extends GdUnitTestSuite
## P3-8: area 1 creatures are quick to defeat with the starting team, later areas stay tougher.

const COMMON_MAX_SECONDS := 1.5
const ELDERWISP_MIN_SECONDS := 5.0
const ELDERWISP_MAX_SECONDS := 8.0


func before_test() -> void:
	GameState.new_game()


## Seconds the new game's team needs for one enemy of `id`, from the real stats.
func _seconds_to_defeat(id: StringName, area_id: StringName = GameState.STARTER_AREA) -> float:
	var dps := 0.0
	for member in GameState.team_members():
		dps += Stats.team_stat(member, &"damage") * Stats.team_stat(member, &"fire_rate")
	return Stats.enemy_hp(id, area_id, false) / dps


func test_common_forest_creatures_go_down_in_about_a_second() -> void:
	for def in Content.spawn_pool(&"forest"):
		if def.tier == CreatureDef.Tier.COMMON:
			assert_float(_seconds_to_defeat(def.id)).is_less_equal(COMMON_MAX_SECONDS)


func test_elderwisp_takes_five_to_eight_seconds() -> void:
	var seconds := _seconds_to_defeat(&"elderwisp")
	assert_float(seconds).is_between(ELDERWISP_MIN_SECONDS, ELDERWISP_MAX_SECONDS)


func test_tougher_tiers_take_longer() -> void:
	assert_float(_seconds_to_defeat(&"glowcap")).is_greater(_seconds_to_defeat(&"mossling"))
	assert_float(_seconds_to_defeat(&"elderwisp")).is_greater(_seconds_to_defeat(&"thornback"))


func test_later_areas_keep_the_difficulty_step() -> void:
	assert_float(StatMath.default_area_difficulty(2)).is_equal(StatMath.AREA_DIFFICULTY_STEP)
