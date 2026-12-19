extends GdUnitTestSuite


func test_small_numbers() -> void:
	assert_str(NumberFormat.short(0)).is_equal("0")
	assert_str(NumberFormat.short(999)).is_equal("999")
	assert_str(NumberFormat.short(12.5)).is_equal("12.5")


func test_suffixes() -> void:
	assert_str(NumberFormat.short(1234)).is_equal("1.23K")
	assert_str(NumberFormat.short(34_500_000)).is_equal("34.5M")
	assert_str(NumberFormat.short(7e9)).is_equal("7.00B")


func test_rounding_moves_up_a_tier() -> void:
	assert_str(NumberFormat.short(999_960)).is_equal("1.00M")


func test_negative() -> void:
	assert_str(NumberFormat.short(-1500)).is_equal("-1.50K")
