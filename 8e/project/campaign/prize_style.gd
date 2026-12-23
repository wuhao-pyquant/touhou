extends RefCounted

static func style(kind: String, age: int, recall: bool) -> Dictionary:
	# Pure display transform data for existing item sprites; no side effects.
	# age is animation ticks at 60 Hz (1 tick = 1/60 s); negative age acts as 0.
	# Returned scale values are actual displayed edge lengths in pixels, not multipliers.
	# Defaults are power_small; unknown kinds use the same fallback.
	var preset: Array = [240, 22.0, 2.0, 0.20, 1.14, 1.03, 0.92, 0.05, 24.0, 1.24, 1.12, 1.00]
	match kind:
		"power_large":
			preset = [300, 38.5, 2.5, 0.24, 1.28, 1.12, 0.94, 0.06, 41.0, 1.37, 1.20, 1.02]
		"life_fragment":
			preset = [360, 30.0, 1.5, 0.30, 0.93, 1.25, 0.99, 0.05, 31.5, 1.00, 1.34, 1.06]
		"bomb_fragment":
			preset = [420, 27.0, 1.2, 0.22, 0.93, 1.04, 1.27, 0.05, 28.2, 1.00, 1.12, 1.36]
		"score_large":
			preset = [180, 34.0, 1.5, 0.16, 1.31, 1.17, 0.93, 0.05, 35.5, 1.38, 1.25, 1.00]
		_:
			pass

	var cycle:=TAU*maxi(0,age)/float(preset[0])
	var phase:=sin(cycle)
	var size:=float(preset[8]) if recall else float(preset[1])+float(preset[2])*phase
	var start:=9 if recall else 4
	var value:=0.0 if recall else float(preset[7])*phase
	var tint:=Color(float(preset[start])+value,float(preset[start+1])+value,float(preset[start+2])+value)
	return {"scale":Vector2.ONE*size,"turn":float(preset[3])*sin(cycle*2.0),"light":tint}
