extends LevelBase
## Wafer Causeway: a high plateau with sugar-cube walls, a broad wavy bridge
## down to the lower terrace, the chute, munchers and goo on the way to the
## hole, a floating island of cones off to the side.


func _init() -> void:
	title = "Wafer Causeway"
	description = "Down the wavy wafer bridge, through the old chute, past the munchers to the hole."
	time_limit = 45.0
	step = 0.50
	break_drop = 0
	# The bridge: low wafer ridges across the way down.
	hump_height = 0.32
	hump_length = 2.0
	heights = [
		"..........................6666",
		".88888888.......444444444.6666",
		".88888888.......444444444.6666",
		".88888888wwwwwww444444444.6666",
		".88888888wwwwwww444444444.6666",
		".88888888wwwwwww444444444.....",
		".88888888.......444444444.....",
		".88888888..........6446.......",
		".88888888.....................",
		"..............................",
		"..............................",
		".333333.......................",
		".333333.......00000000000000..",
		".333333.......00000000000000..",
		".333333.......00000000000000..",
		".333333.......00000000000000..",
		".333333.......00000000000000..",
		"...2222.......00000000000000..",
		"...2222.......00000000000000..",
		"...2222.......00000000000000..",
		"..............00000000000000..",
		"..............00000000000000..",
		"..............................",
		"..............................",
	]
	objects = [
		"..............................",
		"..b...b..........t.....l...P..",
		"........l..........%..........",
		".........MMMMMMM............P.",
		"..S......MMMMMMM..............",
		".........MMMMMMM.......g......",
		"...t....................b.....",
		"........l.....................",
		"..l...t.......................",
		"..............................",
		"..............................",
		"..............................",
		"..b...........t............P..",
		"....A..........AA.............",
		"...............A..............",
		".....P........................",
		"..............A...h...........",
		"..............A............l..",
		"....t.........................",
		"......................$..G....",
		"..........................b...",
		"..............P...............",
		"..............................",
		"..............................",
	]
	extras = [
		{type = "decor", tile = Vector2(13.5, 16.5), yaw = 270.00, y = 0.00, kind = "waterfall"},
		{type = "chute", tile = Vector2(20.5, 9.5), yaw = 0.00, y = 0.00},
		# Broken walls on the ledges off the route, like the concept art.
		{type = "decor", tile = Vector2(4.0, 1.4), yaw = 0.00, kind = "ruin_wall"},
		{type = "decor", tile = Vector2(2.4, 13.0), yaw = 90.00, kind = "ruin_wall"},
		{type = "decor", tile = Vector2(4.5, 16.0), yaw = 0.00, kind = "ruin_wall"},
		{type = "decor", tile = Vector2(27.0, 2.0), yaw = 90.00, kind = "ruin_wall"},
		{type = "decor", tile = Vector2(23.0, 2.4), yaw = 0.00, kind = "ruin_wall"},
		{type = "enemy", tile = Vector2(18, 16), period = 3.40, phase = 0.00, travel = Vector3(8.0, 0, 0.0)},
		{type = "enemy", tile = Vector2(24, 14), period = 4.00, phase = 0.50, travel = Vector3(0.0, 0, 6.0)},
	]
	route = [
		Vector2(2.0, 4.0),
		Vector2(8.0, 4.0),
		Vector2(12.0, 4.0),
		Vector2(16.0, 4.0),
		Vector2(20.0, 4.0),
		Vector2(20.5, 6.0),
		Vector2(20.5, 7.0),
		Vector2(20.5, 9.5),
		Vector2(20.5, 12.5),
		Vector2(20.5, 15.0),
		Vector2(25.0, 19.0),
	]
