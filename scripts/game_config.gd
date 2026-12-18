class_name GameConfig
extends RefCounted

# 0 = MUDAH (Cadet), 1 = NORMAL (Scout), 2 = SULIT (Levi Squad)
static var difficulty: int = 1

const PRESETS := [
	{
		"name": "MUDAH",
		"round_duration": 75.0,
		"titan_count": 6,
		"titan_speed_mult": 0.72,
		"nape_scale": 1.65,
		"gas_drain": 18.0,
		"slash_vr": 2.2,
		"slash_desktop": 4.5,
		"chase_radius": 44.0,
	},
	{
		"name": "NORMAL",
		"round_duration": 60.0,
		"titan_count": 6,
		"titan_speed_mult": 0.95,
		"nape_scale": 1.32,
		"gas_drain": 23.0,
		"slash_vr": 3.0,
		"slash_desktop": 6.0,
		"chase_radius": 52.0,
	},
	{
		"name": "SULIT",
		"round_duration": 50.0,
		"titan_count": 8,
		"titan_speed_mult": 1.25,
		"nape_scale": 1.0,
		"gas_drain": 28.0,
		"slash_vr": 4.0,
		"slash_desktop": 8.5,
		"chase_radius": 64.0,
	},
]


static func current() -> Dictionary:
	return PRESETS[clampi(difficulty, 0, PRESETS.size() - 1)]
