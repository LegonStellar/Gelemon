class_name NumberFormat
extends RefCounted
## Short readable numbers: 999, 1.2K, 34.5M, 7.00B.

const SUFFIXES: Array[String] = ["", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc"]


static func short(value: float) -> String:
	if is_nan(value):
		return "?"
	if is_inf(value):
		return "-∞" if value < 0 else "∞"
	var prefix := "-" if value < 0 else ""
	var v := absf(value)
	if v < 1000.0:
		if v == floorf(v):
			return prefix + str(int(v))
		return prefix + String.num(v, 1)
	var tier := mini(int(floor(log(v) / log(1000.0))), SUFFIXES.size() - 1)
	var scaled := v / pow(1000.0, tier)
	# Rounding can push 999.95K to "1000.0K"; move up a tier instead.
	if scaled >= 999.95 and tier < SUFFIXES.size() - 1:
		tier += 1
		scaled = v / pow(1000.0, tier)
	var decimals := 2 if scaled < 10.0 else (1 if scaled < 100.0 else 0)
	return prefix + String.num(scaled, decimals).pad_decimals(decimals) + SUFFIXES[tier]
