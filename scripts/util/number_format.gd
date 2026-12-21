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


## Like short(), but small values keep `decimals` decimals (1.12, 0.85, 12.50), so small
## changes still show. From 1000 up it is the same as short().
static func precise(value: float, decimals: int = 2) -> String:
	if is_nan(value) or is_inf(value) or absf(value) >= 1000.0:
		return short(value)
	return String.num(value, decimals).pad_decimals(decimals)


## A multiplier with two decimals: x1.12.
static func multiplier(value: float) -> String:
	return "x" + precise(value, 2)
