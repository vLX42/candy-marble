class_name MainGame
extends Node3D
## Game loop: loads levels, runs the Marble Madness style countdown (time left
## carries over to the next level), handles death, checkpoints, the golf hole,
## high scores and the HUD.

## How far the (orthographic) camera sits back from what it looks at. Only
## matters for clipping: tall levels put floors between it and the marble,
## and those must stay in front of the near plane.
const CAM_BACK := 150.0
const LEVELS: Array[GDScript] = [
	preload("res://scripts/levels/level_1.gd"),
	preload("res://scripts/levels/level_2.gd"),
	preload("res://scripts/levels/level_3.gd"),
	preload("res://scripts/levels/level_4.gd"),
	preload("res://scripts/levels/level_5.gd"),
	preload("res://scripts/levels/level_6.gd"),
	preload("res://scripts/levels/level_7.gd"),
	preload("res://scripts/levels/level_8.gd"),
	preload("res://scripts/levels/level_9.gd"),
	preload("res://scripts/levels/level_10.gd"),
	preload("res://scripts/levels/level_11.gd"),
	preload("res://scripts/levels/level_12.gd"),
	preload("res://scripts/levels/level_13.gd"),
	preload("res://scripts/levels/level_14.gd"),
	preload("res://scripts/levels/level_15.gd"),
	preload("res://scripts/levels/level_16.gd"),
	preload("res://scripts/levels/level_17.gd"),
	preload("res://scripts/levels/level_18.gd"),
	preload("res://scripts/levels/level_19.gd"),
	preload("res://scripts/levels/level_20.gd"),
]

const SCENES := {
	"ball": preload("res://scenes/ball.tscn"),
	"enemy": preload("res://scenes/enemy.tscn"),
	"bumper": preload("res://scenes/bumper.tscn"),
	"booster": preload("res://scenes/booster.tscn"),
	"checkpoint": preload("res://scenes/checkpoint.tscn"),
	"goal": preload("res://scenes/goal.tscn"),
	"decor": preload("res://scenes/decor.tscn"),
	"loop": preload("res://scenes/loop.tscn"),
	"pinball": preload("res://scenes/pinball.tscn"),
	"rival": preload("res://scenes/rival.tscn"),
	"chute": preload("res://scenes/chute.tscn"),
	"hopper": preload("res://scenes/hopper.tscn"),
	"stomper": preload("res://scenes/stomper.tscn"),
	"ghost": preload("res://scenes/ghost.tscn"),
	"windmill": preload("res://scenes/windmill.tscn"),
	"catapult": preload("res://scenes/catapult.tscn"),
	"goo": preload("res://scenes/goo.tscn"),
	"secret": preload("res://scenes/secret.tscn"),
	"gate": preload("res://scenes/gate.tscn"),
	"steelie": preload("res://scenes/steelie.tscn"),
	"slime": preload("res://scenes/slime.tscn"),
	"pipe": preload("res://scenes/candy_pipe.tscn"),
	"bird": preload("res://scenes/bird.tscn"),
	"cone": preload("res://scenes/cone.tscn"),
	"goalpad": preload("res://scenes/goal_pad.tscn"),
	"switch": preload("res://scenes/candy_switch.tscn"),
}
## Sugar Rush: pinball hits fill the meter; full = a few seconds of rush.
const RUSH_HITS := 6.0
const RUSH_TIME := 7.0
## Floating candy effects (see candy()).
const STICKY_TIME := 5.0
const DIZZY_TIME := 6.0
## Medal thresholds as multiples of the level's par time.
const MEDALS := [[1.0, "GOLD"], [1.3, "SILVER"], [1.7, "BRONZE"]]

const SkyShader := preload("res://scripts/sky.gdshader")

const CAMERA_ROTATION := Vector3(-35.264, 45.0, 0.0)  # true isometric
const CAMERA_FOLLOW := 5.0
## How fast the playfield turns to follow the track (follow camera setting):
## a spring, so a turn eases in and out instead of lurching off.
const CAMERA_TURN := 3.2
## Follow camera: how far ahead it reads the track, and how long the track must
## point a new way before the view turns.
const CAMERA_LOOK := 8.0
const CAMERA_HOLD := 0.5
## ...and never twice in quick succession.
const CAMERA_COOLDOWN := 2.5
## The view only turns once the track heads this far off "up the screen":
## sideways legs read fine in isometric, only running back down the screen needs a turn.
const CAMERA_TURN_AT := 100.0
const NEXT_LEVEL_DELAY := 3.0
## Entity dictionary keys that are not node properties.
const META_KEYS := ["type", "pos", "yaw", "ground_tile", "y", "tint"]
## Speed knobs per monster type: [property, true = bigger is faster].
const SPEED_KEYS := {
	"enemy": ["period", false], "stomper": ["period", false], "hopper": ["period", false],
	"ghost": ["speed", true], "windmill": ["spin", true],
	"steelie": ["speed", true], "slime": ["period", false],
}

## Set by the title screen before switching to this scene (-1 = use first_level).
static var requested_level := -1
## Custom quest to play instead of the built-in levels (null = campaign).
static var quest: Quest = null
## Test play from the level editor: Esc goes back to the editor, no scores.
static var test_mode := false
## Test play from a picked tile instead of the start (editor "Test from here").
static var test_start := Vector2i(-1, -1)
## Online race (set by Net when the server starts one): no rival, no pausing
## the world, the countdown waits for everyone, other players' marbles show up.
static var net_race := false
## Effects drawn once this run (see _warm_up).
static var _warmed := false
## Tests set this so the candy luck is the same every run (-1 = random).
static var candy_seed := -1
## The level bots switch candy effects off: they check a level can be
## finished, and a dizzy bot near a drop proves nothing (candy_test does them).
static var candy_effects := true

@export var first_level := 0
## Off for tests: stay on the level after reaching the goal.
@export var auto_advance := true
## Off for tests: don't write high scores.
@export var save_scores := true
## 3-2-1-GO before each level (tests turn it off).
@export var countdown := true

const COUNT_TIME := 2.4
## Course preview: the camera glides from the flag back to the start.
const FLY_TIME := 3.2
var _fly_left := 0.0
var _flown := ""
## Best-run ghost: position samples every GHOST_DT seconds of level time.
const GHOST_DT := 0.05
var _count_left := 0.0
var _count_shown := ""
var _ghost_rec := PackedVector3Array()
var _net_wait := false          # online: loaded, waiting for the server's GO
var _net_send := 0.0
var _net_menu := false          # online: the pause menu is open (the world keeps going)
var _remotes := {}              # player id -> RemoteMarble
var _bots := {}                 # online: our bots (we're the host) id -> Rival
var _bot_done := {}             # bot ids whose finish we've reported
var _bot_tags := {}             # bot id -> its floating name (kept upright above the rolling marble)
var _race_clock := 0.0          # online: seconds since GO, still running after we finish (bot times)
var _ghost_play := PackedVector3Array()
var _ghost: Node3D
## Touch controls (tilt or stick) are driving the input actions.
var _touch_driving := false
## Arcade timer (Settings.arcade): seconds left for the whole run.
var time_left := 0.0
var time_up := false
var _bonus_level := -1

var level: LevelBase
var level_index := 0
var world: Node3D
var ball: Ball
var rival: Rival
var race_lost := false
var rival_time := -1.0
var _route_world: Array[Vector2] = []
var _cam_progress := 0.0
var _cam_view := INF
var _cam_hold := 0.0
var _cam_cool := 0.0
var camera: Camera3D
var tilt_shift: TiltShift
var sfx: Sfx
var scores: Scores
var level_time := 0.0
var total_time := 0.0
var falls := 0
var level_falls := 0
var rush_meter := 0.0
var rush_left := 0.0
var sticky_left := 0.0
var dizzy_left := 0.0
var _candy_rng := RandomNumberGenerator.new()
var finished := false
var game_complete := false

var hud: Hud
var _shake := 0.0
var _cam_yaw := deg_to_rad(45.0)
var _cam_yaw_vel := 0.0
## The smoothed point the camera looks at. The camera sits a fixed distance
## back from it, so turning the view spins round the marble and never swings
## it off the screen.
var _cam_at := Vector3.ZERO
var _env: Environment
var _sun: DirectionalLight3D


func _ready() -> void:
	add_to_group("game")
	# Keeps reading Esc while paused; the world below pauses.
	process_mode = Node.PROCESS_MODE_ALWAYS
	if test_mode:
		save_scores = false
		auto_advance = false
	if net_race:
		save_scores = false
		auto_advance = false
		Net.go.connect(_net_go)
		Net.remote_state.connect(_net_state)
		Net.finish_update.connect(_net_finish_update)
		Net.results.connect(_net_results)
		Net.status_changed.connect(_net_status)
	scores = Scores.new(save_scores)
	_setup_input()
	_setup_environment()
	_setup_camera()
	_setup_hud()
	sfx = Sfx.new()
	add_child(sfx)
	if requested_level >= 0:
		first_level = requested_level
		requested_level = -1
	start_level(first_level)


## Music per level (audio/*.mp3), crossfaded on level change.
const LEVEL_MUSIC := [
	"Ticking_Gumdrop_Lane", "Gumball_Velocity", "Spun_Sugar_Waltz", "Sugar_Coated_Dash", "Gumball_Velocity_2",
	"Ticking_Gumdrop_Lane", "Spun_Sugar_Waltz", "Sugar_Coated_Dash", "Gumball_Velocity", "Gumball_Velocity_2",
	"Gumball_Velocity", "Tiptoeing_Through_Taffy", "Sunlight_On_Frosting", "Spun_Sugar_Waltz", "Sugar_Marble_Tumble",
	"Ticking_Gumdrop_Lane", "Sugar_Marble_Tumble", "Sunlight_On_Frosting", "Tiptoeing_Through_Taffy", "Candy_Marble_Sprint",
]
const FINISH_MUSIC := "Gold_Star_Finish"
const MUSIC_DB := -9.0

var _music: AudioStreamPlayer
var _music_name := ""


func play_music(track: String) -> void:
	if track == _music_name:
		return
	var path := "res://audio/%s.mp3" % track
	if not ResourceLoader.exists(path):
		return
	_music_name = track
	var stream: AudioStreamMP3 = load(path)
	stream.loop = true
	var old := _music
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	_music.stream = stream
	_music.volume_db = -40.0
	add_child(_music)
	_music.play()
	create_tween().tween_property(_music, "volume_db", MUSIC_DB, 1.2)
	if old:
		var tw := create_tween()
		tw.tween_property(old, "volume_db", -40.0, 1.2)
		tw.tween_callback(old.queue_free)


# --- Levels -----------------------------------------------------------------

func start_level(index: int) -> void:
	level_index = index
	play_music(LEVEL_MUSIC[index % LEVEL_MUSIC.size()])
	var data: LevelBase = quest.make_level(index) if quest else LEVELS[index].new()
	load_level(data)


func level_count() -> int:
	return quest.levels.size() if quest else LEVELS.size()


## Loads any LevelBase (tests use this for their own maps).
func load_level(data: LevelBase) -> void:
	if world:
		remove_child(world)
		world.queue_free()
	level = data
	level.build()
	finished = false
	level_time = 0.0
	level_falls = 0
	rush_meter = 0.0
	rush_left = 0.0
	sticky_left = 0.0
	dizzy_left = 0.0
	if candy_seed >= 0:
		_candy_rng.seed = hash(candy_seed * 7919 + level_index)
	else:
		_candy_rng.randomize()

	world = Node3D.new()
	world.name = "World"
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	world.add_child(Terrain.new(level))
	var backdrop := Backdrop.new()
	backdrop.setup(level, hash(level.title))
	world.add_child(backdrop)

	ball = SCENES.ball.instantiate()
	ball.position = ground(level.spawn) + Vector3.UP * 0.6
	if test_mode and test_start.x >= 0 and level.is_tile_ground(test_start.x, test_start.y):
		ball.position = ground(level.tile_center(test_start.x, test_start.y)) + Vector3.UP * 0.6
	if net_race:
		ball.position = _net_spawn(int(Net.players.get(Net.my_id(), {}).get("slot", 0)))
	world.add_child(ball)
	ball.died.connect(_on_ball_died)
	ball.silly = level.silly
	ball.landed.connect(_on_ball_landed)
	ball.bonked.connect(func(impact: float) -> void:
		sfx.play("bonk", clampf(-20.0 + impact * 2.5, -20.0, -4.0), 0.12))
	ball.break_drop = level.break_drop * level.step + 0.3 if level.break_drop > 0 else 0.0
	rival = null
	race_lost = false
	rival_time = -1.0
	_route_world.clear()
	for t in level.route:
		_route_world.append(level.tile_center_f(t))
	if level.race and not net_race:
		rival = SCENES.rival.instantiate()
		rival.level = level
		rival.position = ground(level.spawn + Vector2(0, LevelBase.TILE)) + Vector3.UP * 0.6
		rival.cruise *= level.rival_speed
		world.add_child(rival)
		Palette.tint(rival, level.rival_tint)
	for e in level.entities:
		var node := _place(e)
		if node is Goal:
			node.reached.connect(_on_goal)
			node.rival_reached.connect(_on_rival_goal)

	_cam_progress = 0.0
	_cam_view = INF
	_cam_hold = 0.0
	_cam_cool = 0.0
	_cam_yaw = _wanted_yaw()
	_snap_camera()
	camera.size = Settings.camera_size() * level.view_zoom
	hud.set_level(level_index + 1, level.title, level.time_limit, level.race or net_race)
	_update_best_label()
	var intro := "%s\nPar %.0f s.  Roll to the %s!" % [level.title, level.time_limit, "hole" if level.hole else "goal"]
	if level.race:
		intro = "%s\nRace the licorice ball to the hole!" % level.title
	if Settings.arcade and not test_mode and _bonus_level != level_index:
		# Each level adds its bonus once; retries don't.
		_bonus_level = level_index
		var bonus := snappedf(level.time_limit * 0.8, 5.0)
		time_left += bonus
		intro = "%s\n+%.0f seconds.  %.0f s on the clock." % [level.title, bonus, time_left]
	if level.silly:
		intro = "%s\nEverything you know is wrong!" % level.title
	elif level.description != "":
		var d := level.description.replace("\n", " ")
		intro = "%s\n%s" % [level.title, d if d.length() <= 90 else d.substr(0, 87) + "..."]
	if net_race:
		var series := "Race %d of %d.  " % [Net.round_no + 1, Net.rounds] if Net.rounds > 1 else ""
		intro = "%s\n%sOnline race. Waiting for everyone..." % [level.title, series]
	show_message(intro, 3.0)
	_count_left = COUNT_TIME if countdown else 0.0
	_count_shown = ""
	# Fly over the course the first time a level loads (not on restarts).
	var id := _score_key()
	_fly_left = FLY_TIME if countdown and _flown != id and _route_world.size() >= 2 else 0.0
	_flown = id
	if _fly_left > 0.0:
		_cam_yaw = deg_to_rad(level.view_yaw if level.fixed_view else 45.0)
		_snap_camera()
		camera.size = Settings.camera_size() * level.view_zoom * 1.35
	if _count_left > 0.0:
		ball.input_lock = _count_left + _fly_left
		if rival:
			rival.set("_wait", _count_left + _fly_left)
	_ghost_rec = PackedVector3Array()
	_setup_ghost()
	if net_race:
		_net_setup()
	if not _warmed:
		# Next frame, once the camera is on the level.
		get_tree().create_timer(0.1).timeout.connect(_warm_up)


func _place(e: Dictionary) -> Node3D:
	return MainGame.spawn_entity(e, level, world)


## Instances one level entity under `parent` (the editor uses this too).
static func spawn_entity(e: Dictionary, lvl: LevelBase, parent: Node3D) -> Node3D:
	var node: Node3D = SCENES[e.type].instantiate()
	node.position = Vector3(e.pos.x, lvl.height(e.pos.x, e.pos.y), e.pos.y)
	if e.has("ground_tile"):
		var gt: Vector2i = e.ground_tile
		node.position.y = lvl.surface(gt.x, gt.y, (gt.x + 0.5) * LevelBase.TILE, (gt.y + 0.5) * LevelBase.TILE)
	if e.has("y"):
		node.position.y = e.y
	if e.type == "goal":
		node.position.y = lvl.height(e.pos.x + LevelBase.HOLE_RADIUS + 0.05, e.pos.y)
	node.rotation_degrees.y = e.get("yaw", 0.0)
	for key: String in e:
		if key not in META_KEYS:
			node.set(key, e[key])
	if SPEED_KEYS.has(e.type) and not is_equal_approx(lvl.monster_speed, 1.0):
		var k: Array = SPEED_KEYS[e.type]
		var v: float = node.get(k[0])
		node.set(k[0], v * lvl.monster_speed if k[1] else v / maxf(lvl.monster_speed, 0.05))
	parent.add_child(node)
	if SPEED_KEYS.has(e.type):
		Palette.tint(node, e.get("tint", lvl.monster_tint))
	elif e.has("tint"):
		Palette.tint(node, e.tint)
	return node


func ground(p: Vector2) -> Vector3:
	return Vector3(p.x, level.height(p.x, p.y), p.y)


func _score_key() -> String:
	if quest:
		return "quest:%s:%d:%s" % [quest.id, level_index, level.title]
	return "level:" + level.title


func _run_key() -> String:
	return "quest_run:" + quest.id if quest else "run"


# --- Loop -------------------------------------------------------------------

func _process(delta: float) -> void:
	if is_instance_valid(ball):
		tilt_shift.follow(camera, ball.global_position, delta, level.view_drop)
	if _handle_pause():
		return
	if _fly_left > 0.0:
		_fly_left -= delta
		for a in ["up", "down", "left", "right"]:
			if Input.is_action_just_pressed(a):
				_fly_left = 0.0
		if _fly_left <= 0.0:
			_fly_left = 0.0
			ball.input_lock = _count_left
			if rival:
				rival.set("_wait", _count_left)
	elif _net_wait:
		pass
	elif _count_left > 0.0:
		_count_left -= delta
		var n := "GO!" if _count_left <= 0.0 else str(ceili(_count_left / (COUNT_TIME / 3.0)))
		if n != _count_shown:
			_count_shown = n
			hud.show_count(n)
			if n == "GO!":
				Tilt.calibrate()
			sfx.play("go" if n == "GO!" else "tick", -4.0 if n == "GO!" else -8.0, 0.0)
	elif not finished and not game_complete:
		total_time += delta
		level_time += delta
		_record_ghost()
		if Settings.arcade and not test_mode:
			time_left -= delta
			if time_left <= 0.0:
				_time_up()
	_touch_input()
	_update_ghost()
	if ball and ball.alive and not finished:
		sfx.set_roll(Vector2(ball.linear_velocity.x, ball.linear_velocity.z).length(), ball.is_grounded(), delta)
	else:
		sfx.set_roll(0.0, false, delta)
	var place := "1st" if race_position() == 1 else "2nd"
	if race_lost:
		place = "LOST"
	if net_race:
		if not _net_wait and _count_left <= 0.0:
			_race_clock += delta
		place = _net_place()
		_net_tick(delta)
		for id: int in _bot_tags:
			var bot: Node3D = _bots.get(id)
			var tag: Label3D = _bot_tags[id]
			if is_instance_valid(bot) and is_instance_valid(tag):
				tag.global_position = bot.global_position + Vector3.UP * 1.1
				tag.visible = bot.visible
	if Settings.arcade and not test_mode:
		hud.update(maxf(time_left, 0.0), time_left < 10.0, falls, place)
	else:
		hud.update(level_time, level_time > level.time_limit, falls, place)
	_update_rush(delta)

	var target_yaw := _wanted_yaw(delta)
	if _fly_left > 0.0:
		target_yaw = deg_to_rad(level.view_yaw if level.fixed_view else 45.0)
	# Critically damped spring towards the wanted view.
	var dt := minf(delta, 0.05)
	_cam_yaw_vel += (CAMERA_TURN * CAMERA_TURN * angle_difference(_cam_yaw, target_yaw) - 2.0 * CAMERA_TURN * _cam_yaw_vel) * dt
	_cam_yaw = wrapf(_cam_yaw + _cam_yaw_vel * dt, -PI, PI)
	camera.rotation = Vector3(deg_to_rad(CAMERA_ROTATION.x), _cam_yaw, 0.0)
	if dizzy_left > 0.0:
		# Tipsy view: a slow sway that fades out in the last second.
		camera.rotation.z = sin(level_time * 1.7) * deg_to_rad(5.0) * minf(dizzy_left, 1.0)
	# Upright phones: keep the track's width in view and show more road ahead.
	camera.keep_aspect = Camera3D.KEEP_WIDTH if Tilt.is_portrait() else Camera3D.KEEP_HEIGHT
	var want_size := Settings.camera_size() * level.view_zoom * (1.35 if _fly_left > 0.0 else 1.0)
	camera.size = lerpf(camera.size, want_size, 1.0 - exp(-3.0 * delta))
	var k := 1.0 - exp(-CAMERA_FOLLOW * delta)
	_cam_at = _cam_at.lerp(_camera_focus(), k)
	camera.global_position = _cam_at + camera.global_basis.z * CAM_BACK
	if _shake > 0.0:
		camera.h_offset = randf_range(-_shake, _shake)
		camera.v_offset = randf_range(-_shake, _shake)
		_shake = maxf(0.0, _shake - delta * 1.5)
	else:
		camera.h_offset = 0.0
		camera.v_offset = 0.0
		camera.v_offset = 0.0

	if Input.is_action_just_pressed("pause") and (finished or game_complete):
		_leave()
		return
	if Input.is_action_just_pressed("restart") and not net_race:
		_restart()


func _restart() -> void:
	if time_up:
		# Arcade game over: a fresh run from the first level.
		time_up = false
		time_left = 0.0
		_bonus_level = -1
		falls = 0
		total_time = 0.0
		start_level(0)
		return
	if game_complete:
		time_left = 0.0
		_bonus_level = -1
		game_complete = false
		falls = 0
		total_time = 0.0
		start_level(0)
	else:
		start_level(level_index)


# --- Arcade timer --------------------------------------------------------------

func _time_up() -> void:
	time_left = 0.0
	time_up = true
	finished = true
	ball.input_lock = 99.0
	sfx.stop_roll()
	sfx.play("timeup")
	hud.show_results({title = "Time's up!", info = "You made it to level %d   Falls %d" % [level_index + 1, falls],
		hint = "R  start over      Esc  menu"})


# --- Touch controls -----------------------------------------------------------

## Phone tilt (or the drag stick) presses the same actions as the keyboard.
func _touch_input() -> void:
	if ball and OS.has_feature("web"):
		Tilt.report(ball.global_position, level_time, Input.get_vector("left", "right", "up", "down"))
	if not Tilt.is_touch():
		return
	var v := Tilt.vector() if Tilt.active() else Tilt.stick_vector()
	if v == Vector2.ZERO and not _touch_driving:
		return
	_touch_driving = v != Vector2.ZERO
	_touch_press("right", v.x)
	_touch_press("left", -v.x)
	_touch_press("down", v.y)
	_touch_press("up", -v.y)


func _touch_press(action: String, value: float) -> void:
	if value > 0.05:
		Input.action_press(action, value)
	else:
		Input.action_release(action)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		var playing := not get_tree().paused and not finished and not game_complete
		if playing and (Settings.control_mode == "stick" or not Tilt.active()):
			Tilt.handle_touch(event)
		elif not playing:
			Tilt.release_stick()


# --- Pause ------------------------------------------------------------------

## Esc / Start pauses mid-level. Returns true while paused.
func _handle_pause() -> bool:
	if net_race:
		if Input.is_action_just_pressed("pause") and not finished:
			_toggle_net_menu()
		return false
	var tree := get_tree()
	if tree.paused:
		sfx.stop_roll()
	if Input.is_action_just_pressed("pause") and not finished and not game_complete:
		if tree.paused:
			_resume()
		else:
			tree.paused = true
			hud.show_pause("Back to the editor" if test_mode else "Quit to menu")
		return true
	return tree.paused


func _resume() -> void:
	get_tree().paused = false
	hud.hide_pause()


func _on_pause_action(action: String) -> void:
	match action:
		"resume":
			_resume()
			_net_menu = false
		"restart":
			_resume()
			start_level(level_index)
		"camera":
			Settings.set_value("camera_follow", not Settings.camera_follow)
			hud.show_pause(_pause_label(), net_race)
		"tilt_shift":
			Settings.set_value("tilt_shift", not Settings.tilt_shift)
			hud.show_pause(_pause_label(), net_race)
		"toggle":
			if net_race:
				if finished:
					_leave()
				else:
					_toggle_net_menu()
			elif get_tree().paused:
				_resume()
			elif finished or game_complete:
				_leave()
			else:
				get_tree().paused = true
				hud.show_pause("Back to the editor" if test_mode else "Quit to menu")
		"calibrate":
			Tilt.calibrate()
			_resume()
		"retry":
			_resume()
			_restart()
		"next":
			if finished and not game_complete and level_index < level_count() - 1 and not race_lost:
				start_level(level_index + 1)
		"controls":
			Settings.set_value("control_mode", "stick" if Settings.control_mode == "tilt" else "tilt")
			hud.show_pause("Back to the editor" if test_mode else "Quit to menu")
		"ghost":
			Settings.set_value("ghost", not Settings.ghost)
			_setup_ghost()
			hud.show_pause("Back to the editor" if test_mode else "Quit to menu")
		"quit":
			_resume()
			_leave()


func _leave() -> void:
	if net_race:
		net_race = false
		Net.leave_race()
		TitleScreen.open_page = "online"
		Transition.go("res://scenes/title.tscn")
		return
	if test_mode:
		test_mode = false
		test_start = Vector2i(-1, -1)
		quest = null
		Transition.go("res://scenes/editor.tscn")
	else:
		if quest:
			TitleScreen.open_page = "quests"
		quest = null
		Transition.go("res://scenes/title.tscn")


# --- Best-run ghost -----------------------------------------------------------

func _ghost_path() -> String:
	return "user://ghosts/%s.ghost" % _score_key().md5_text()


func _record_ghost() -> void:
	if ball == null:
		return
	while _ghost_rec.size() * GHOST_DT <= level_time:
		_ghost_rec.append(ball.global_position)


func _save_ghost() -> void:
	if not save_scores or _ghost_rec.size() < 2:
		return
	DirAccess.make_dir_recursive_absolute("user://ghosts")
	var f := FileAccess.open(_ghost_path(), FileAccess.WRITE)
	if f:
		f.store_var(_ghost_rec)


## A see-through marble replaying your best run on this level.
func _setup_ghost() -> void:
	if _ghost:
		_ghost.queue_free()
		_ghost = null
	_ghost_play = PackedVector3Array()
	if not save_scores or not Settings.ghost or not FileAccess.file_exists(_ghost_path()):
		return
	var f := FileAccess.open(_ghost_path(), FileAccess.READ)
	var data: Variant = f.get_var() if f else null
	if not data is PackedVector3Array or data.size() < 2:
		return
	_ghost_play = data
	_ghost = Node3D.new()
	world.add_child(_ghost)
	_ghost.global_position = _ghost_play[0]
	Palette.load_model(_ghost, "ball")
	Palette.tint(_ghost, Color("#8CC9F0"))
	Palette.ghostify(_ghost, 0.55)
	var tag := Label3D.new()
	tag.text = "BEST"
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 40
	CandyText.style_3d(tag, Color(CandyText.PASTELS[4], 0.9))
	tag.fixed_size = true
	tag.pixel_size = 0.0011
	tag.outline_modulate = Color(CandyText.CHOCOLATE, 0.6)
	tag.position = Vector3.UP * 0.95
	_ghost.add_child(tag)


func _update_ghost() -> void:
	if _ghost == null or _ghost_play.is_empty():
		return
	var f := level_time / GHOST_DT
	var i := int(f)
	if i >= _ghost_play.size() - 1:
		_ghost.global_position = _ghost_play[_ghost_play.size() - 1]
		_ghost.visible = false
		return
	_ghost.visible = true
	_ghost.global_position = _ghost_play[i].lerp(_ghost_play[i + 1], f - i)


## Pinball toys call this. Only hits near the player count.
func charge(amount: float, at: Vector3) -> void:
	if ball == null or finished or rush_left > 0.0:
		return
	if at.distance_to(ball.global_position) > 4.0:
		return
	rush_meter = minf(1.0, rush_meter + amount / RUSH_HITS)
	if rush_meter >= 0.999:
		rush_meter = 0.0
		_start_rush()


func _start_rush() -> void:
	_end_sticky()
	rush_left = RUSH_TIME
	ball.rush = true
	sfx.play("rush" if sfx.has("rush") else "boost")
	cheer("SUGAR RUSH!", ball.global_position + Vector3.UP * 2.2)
	if _music:
		_music.pitch_scale = 1.08


## Floating candy (decor.gd) the player rolled through. Every one is a
## gamble: a Sugar Rush, sticky toffee (slow for a while) or dizzy (wobbly
## steering and a swaying view).
func candy(_kind: String, at: Vector3, who: Node) -> void:
	if who != ball or finished or not candy_effects:
		return
	sfx.play("coin", -6.0)
	burst(at, [Palette.PINK, Palette.LEMON, Palette.MINT, Palette.SKY], 18, 3.0)
	var roll := _candy_rng.randf()
	if roll < 0.4:
		rush_meter = 0.0
		_start_rush()
	elif roll < 0.7:
		rush_left = 0.0
		ball.rush = false
		sticky_left = STICKY_TIME
		ball.sticky = true
		cheer("STICKY!", ball.global_position + Vector3.UP * 2.2)
		show_message("Sticky toffee! Slow for %d s" % STICKY_TIME, 1.8)
	else:
		dizzy_left = DIZZY_TIME
		ball.dizzy = true
		cheer("DIZZY!", ball.global_position + Vector3.UP * 2.2)
		show_message("Dizzy! The steering wobbles for %d s" % DIZZY_TIME, 1.8)


func _end_sticky() -> void:
	sticky_left = 0.0
	if ball:
		ball.sticky = false


func _update_rush(delta: float) -> void:
	if rush_left > 0.0:
		rush_left -= delta
		hud.set_rush(rush_left / RUSH_TIME, true, rush_left)
		if rush_left <= 0.0 or finished:
			rush_left = 0.0
			ball.rush = false
			if _music:
				_music.pitch_scale = 1.0
	else:
		hud.set_rush(rush_meter, false, 0.0)
	if sticky_left > 0.0:
		sticky_left -= delta
		if sticky_left <= 0.0 or finished:
			_end_sticky()
	if dizzy_left > 0.0:
		dizzy_left -= delta
		if dizzy_left <= 0.0 or finished:
			dizzy_left = 0.0
			ball.dizzy = false


## 1 if the player is ahead of the rival along the route, else 2.
func race_position() -> int:
	if rival == null:
		return 1
	if rival.finished:
		return 1 if finished and not race_lost else 2
	var me := LevelBase.route_progress(_route_world, Vector2(ball.global_position.x, ball.global_position.z))
	var them := LevelBase.route_progress(_route_world, Vector2(rival.global_position.x, rival.global_position.z))
	return 1 if me >= them else 2


func _on_rival_goal() -> void:
	if net_race:
		return   # online bots report their own finish (_net_tick)
	rival_time = level_time
	if finished:
		return
	# You can still roll home, but the level isn't cleared.
	race_lost = true
	sfx.play("timeup")
	cheer("RIVAL WINS", rival.global_position + Vector3.UP * 1.5)
	hud.sticky = "Rival wins!\nThe licorice ball got there first.  Finish anyway, or R to race again"
	show_message(hud.sticky)


## Camera yaw: fixed for levels that ask for it (tall descents), else the
## track-follow view or the plain isometric one.
func _wanted_yaw(delta := 0.0) -> float:
	if level.fixed_view:
		return deg_to_rad(level.view_yaw)
	return _track_yaw(delta) if Settings.camera_follow else deg_to_rad(45.0)


## Camera yaw that points the track just ahead of the ball up the screen.
func _track_yaw(delta := 0.0) -> float:
	if _route_world.size() < 2 or ball == null:
		return _cam_yaw
	var pos := Vector2(ball.global_position.x, ball.global_position.z)
	_cam_progress = _local_progress(pos, _cam_progress)
	# Where the track heads over the next few tiles (by distance, not by
	# waypoint, so tight zig-zags and dense maze routes average out).
	var here := _route_point(_cam_progress)
	var ahead := _route_ahead(_cam_progress, CAMERA_LOOK)
	var d := ahead - here
	if d.length() < 1.0:
		return _cam_view
	# Camera forward (-basis.z) along d: the track ahead points up the screen,
	# so "up" on the stick always means "forward". Snap to the four isometric
	# views and only turn when the track has clearly swung round for a moment,
	# so wiggles, bumpers and U-turns don't spin the playfield about.
	var raw := atan2(-d.x, -d.y)
	var want := deg_to_rad(45.0) + roundf((raw - deg_to_rad(45.0)) / (PI / 2.0)) * (PI / 2.0)
	if is_equal_approx(_cam_view, INF):
		_cam_view = want
	_cam_cool -= delta
	if _cam_cool <= 0.0 and absf(angle_difference(want, _cam_view)) > 0.1 and absf(angle_difference(raw, _cam_view)) > deg_to_rad(CAMERA_TURN_AT):
		_cam_hold += delta
		if _cam_hold > CAMERA_HOLD:
			_cam_view = want
			_cam_hold = 0.0
			_cam_cool = CAMERA_COOLDOWN
	else:
		_cam_hold = 0.0
	return _cam_view


## Route progress near the last one: it only moves on along the next few legs,
## so a route that doubles back past itself can't make the camera jump across.
## Falls back to the whole route after a respawn or a big shortcut.
func _local_progress(pos: Vector2, last: float) -> float:
	var n := _route_world.size()
	var best := last
	var best_d := INF
	for i in range(clampi(int(last), 0, n - 2), clampi(int(last) + 4, 0, n - 1)):
		var a := _route_world[i]
		var b := _route_world[i + 1]
		var q := Geometry2D.get_closest_point_to_segment(pos, a, b)
		var dd := q.distance_to(pos)
		if dd < best_d - 0.01:
			best_d = dd
			best = maxf(last, i + a.distance_to(q) / maxf(a.distance_to(b), 0.001))
	# Far off the nearby legs: only jump to another part of the route when it's
	# clearly closer (a respawn), not just because a wide area strays off the line.
	if best_d > 6.0:
		var g := LevelBase.route_progress(_route_world, pos)
		if _route_point(g).distance_to(pos) < best_d - 4.0:
			best = g
	return best


## The route point `dist` world units further on from `progress`.
func _route_ahead(progress: float, dist: float) -> Vector2:
	var i := clampi(int(progress), 0, _route_world.size() - 2)
	var p := _route_point(progress)
	while i < _route_world.size() - 1:
		var nxt := _route_world[i + 1]
		var seg := p.distance_to(nxt)
		if seg >= dist:
			return p.move_toward(nxt, dist)
		dist -= seg
		p = nxt
		i += 1
	return p


func _route_point(progress: float) -> Vector2:
	var i := clampi(int(progress), 0, _route_world.size() - 2)
	return _route_world[i].lerp(_route_world[i + 1], clampf(progress - i, 0.0, 1.5))


## Puts the camera straight on its target (level start, flyover).
func _snap_camera() -> void:
	_cam_yaw_vel = 0.0
	camera.rotation = Vector3(deg_to_rad(CAMERA_ROTATION.x), _cam_yaw, 0.0)
	_cam_at = _camera_focus()
	camera.global_position = _cam_at + camera.global_basis.z * CAM_BACK


## What the camera looks at: the marble, or the flyover point along the route.
func _camera_focus() -> Vector3:
	if _fly_left <= 0.0 or _route_world.size() < 2:
		return ball.global_position + Vector3.DOWN * level.view_drop
	# Ease from the flag (route end) back to the start.
	var u := 1.0 - _fly_left / FLY_TIME
	u = u * u * (3.0 - 2.0 * u)
	var p := _route_point((_route_world.size() - 1) * (1.0 - u))
	return Vector3(p.x, level.height(p.x, p.y), p.y)


# --- Events -----------------------------------------------------------------

func _on_ball_died() -> void:
	falls += 1
	_end_sticky()
	dizzy_left = 0.0
	ball.dizzy = false
	level_falls += 1
	if ball.death_cause == "melt":
		# Melted in sour goo: a green splash instead of the candy pop.
		ball.death_cause = ""
		sfx.play("goo")
		burst(ball.global_position, [Color("#9BE35A"), Color("#6FD13A"), Color("#DFFFB0")], 22, 3.5)
		_shake = 0.15
		return
	sfx.play("pop")
	burst(ball.global_position, [Palette.WHITE, Palette.RASPBERRY, Palette.PINK], 28, 5.0)
	_shake = 0.3


func _on_ball_landed(impact: float) -> void:
	sfx.play("land", clampf(-22.0 + impact * 1.6, -22.0, -3.0), 0.1)
	if impact > 5.0:
		dust(ball.global_position - Vector3.UP * 0.45, clampf(impact / 12.0, 0.3, 1.0))
		_shake = maxf(_shake, clampf(impact * 0.012, 0.0, 0.18))


## Candy-dust puff where the marble lands.
func dust(pos: Vector3, amount: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var mesh := Palette.sphere(0.12)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1, 0.97, 0.93, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mesh.material = mat
	p.mesh = mesh
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = int(10 + 16 * amount)
	p.lifetime = 0.55
	p.direction = Vector3.UP
	p.spread = 85.0
	p.flatness = 0.7
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 3.5 * amount + 1.5
	p.gravity = Vector3(0, -3, 0)
	p.damping_min = 3.0
	p.damping_max = 5.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.6
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.9))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = fade
	world.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)
	return p


func _on_goal() -> void:
	# Nothing counts before GO (the marble can't move then anyway).
	if finished or _fly_left > 0.0 or _count_left > 0.0 or _net_wait:
		return
	finished = true
	if net_race:
		sfx.play("goal")
		burst(ball.global_position + Vector3.UP * 0.8, [Palette.LEMON, Palette.PINK, Palette.MINT, Palette.LILAC, Palette.SKY], 60, 7.0)
		Net.report_finish(level_time, level_falls)
		hud.show_results({title = "Finished!", time = level_time,
			info = "Waiting for the others...", buttons = [["Leave race", "quit"]]})
		return
	if race_lost:
		sfx.play("pop")
		hud.show_results({title = "2nd place", time = level_time,
			info = "The licorice ball won by %.2f s" % (level_time - rival_time),
			hint = "R  race again      Esc  %s" % ("editor" if test_mode else "menu")})
		return
	if rival and not race_lost:
		rival.finished = true
	if quest == null:
		scores.unlock(level_index + 2)
	sfx.play("goal")
	burst(ball.global_position + Vector3.UP * 0.8, [Palette.LEMON, Palette.PINK, Palette.MINT, Palette.LILAC, Palette.SKY], 60, 7.0)
	var rank := scores.submit(_score_key(), level_time)
	if rank == 0:
		_record_ghost()
		_save_ghost()
	_update_best_label()
	var medal := medal_for(level_time, level.time_limit)
	var res := {
		title = "You win the race!" if rival else "In the hole!" if level.hole else "GOAL!",
		time = level_time, medal = medal,
		badge = "NEW BEST!" if rank == 0 else ("#%d ON THE BOARD" % (rank + 1) if rank > 0 else ""),
		info = "Par %.0f s   Falls %d" % [level.time_limit, level_falls],
		board_title = "BEST TIMES", board = scores.top(_score_key()), highlight = rank,
		hint = "Next level coming up...      R  retry" if auto_advance else "R  retry      Esc  menu",
		confetti = rank == 0 or medal == "GOLD",
		next = level_index < level_count() - 1 and not test_mode,
	}
	if Settings.arcade and not test_mode:
		res.info += "   Time left %.0f s" % time_left
	if test_mode:
		res.hint = "R  retry      Esc  back to the editor"
		hud.show_results(res)
		return
	var idx := level_index
	if idx == level_count() - 1:
		game_complete = true
		play_music(FINISH_MUSIC)
		var run_rank := scores.submit(_run_key(), total_time)
		res.title = "%s complete!" % quest.name if quest else "All %d levels done!" % LEVELS.size()
		res.info = "Whole run %.2f s   %d falls%s" % [total_time, falls, "   NEW RECORD!" if run_rank == 0 else ""]
		res.board_title = "BEST RUNS"
		res.board = scores.top(_run_key())
		res.highlight = run_rank
		res.hint = "R  play again      Esc  menu"
		hud.show_results(res)
		return
	hud.show_results(res)
	if not auto_advance:
		return
	await get_tree().create_timer(NEXT_LEVEL_DELAY).timeout
	if level_index == idx and finished:
		start_level(idx + 1)


static func medal_for(time: float, par: float) -> String:
	for m in MEDALS:
		if time <= par * m[0]:
			return m[1]
	return ""


func _update_best_label() -> void:
	var best := scores.best(_score_key())
	hud.set_best(best)


## A floor switch was pressed: timed gates get a countdown banner.
func on_switch(open_time: float) -> void:
	sfx.play("go", -6.0, 0.0)
	if open_time > 0.0:
		show_message("Gate open!\n%.0f seconds, go go go!" % open_time, minf(open_time, 3.0))
	else:
		show_message("Click!\nSomething opened.", 1.6)


## A lever flipped its gates over.
func on_toggle(at: Vector3) -> void:
	sfx.play("coin", -6.0, 0.0)
	cheer("CLICK-CLACK!", at + Vector3.UP * 1.5)


## One more switch of a puzzle set is down.
func on_puzzle_step(done: int, total: int, at: Vector3) -> void:
	sfx.play("coin", -6.0, 0.0)
	cheer("%d OF %d" % [done, total], at + Vector3.UP * 1.5)


## A puzzle set popped back up (wrong order, or too slow).
func on_puzzle_reset(why: String, at: Vector3) -> void:
	sfx.play("bonk", -4.0, 0.0)
	_shake = maxf(_shake, 0.1)
	cheer(why, at + Vector3.UP * 1.5)


## A pinball drop-target bank at `at` was cleared: open the gates it guards.
func bank_cleared(at: Vector3) -> void:
	for g in get_tree().get_nodes_in_group("gate"):
		if g.channel == "targets" and g.global_position.distance_to(at) < 40.0:
			g.trigger(0.0)
	show_message("Targets down!\nThe exit gate is open.", 2.0)


## Positional-ish one-shot for toys: quieter the further from the marble.
func play_sound(sound: String, at: Vector3) -> void:
	var d := at.distance_to(ball.global_position) if ball else 0.0
	sfx.play(sound, clampf(-4.0 - d * 0.8, -26.0, -4.0))


func on_bump(pos: Vector3) -> void:
	sfx.play("boing")
	_shake = maxf(_shake, 0.12)
	charge(1.0, pos)


func on_stomp(pos: Vector3) -> void:
	var d := pos.distance_to(ball.global_position) if ball else 99.0
	if d < 14.0:
		sfx.play("pop", -14.0 + (14.0 - d))
		_shake = maxf(_shake, 0.25 * (1.0 - d / 14.0))


func on_boost(pos: Vector3) -> void:
	sfx.play("boost", -9.0)
	charge(0.5, pos)


func on_checkpoint(_pos: Vector3) -> void:
	sfx.play("checkpoint")
	show_message("Checkpoint!", 1.2)


## Sound for each shout (monsters, toys and hazards announce themselves).
const CHEER_SOUNDS := {"SPLAT!": "splat", "SOUR!": "goo", "WHOOSH!": "whoosh", "LOOP!": "whoosh",
	"WHEEE!": "whoosh", "SWAT!": "bonk", "ALL STARS!": "coin", "TARGETS!": "coin", "HOOP!": "coin",
	"BOOM": "cannon", "BOOM!": "cannon"}


## Little floating shout for fun moments (loops, cannons, medals).
func cheer(text: String, at: Vector3) -> void:
	if CHEER_SOUNDS.has(text):
		var d := at.distance_to(ball.global_position) if ball else 0.0
		sfx.play(CHEER_SOUNDS[text], clampf(-2.0 - d * 0.8, -24.0, -2.0))
	_popup(text, at, CandyText.PASTELS[2], 1.3)


func _popup(text: String, at: Vector3, col: Color, size: float = 1.0) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = int(72 * size)
	l.pixel_size = 0.01
	CandyText.style_3d(l, col)
	world.add_child(l)
	l.global_position = at
	l.scale = Vector3.ONE * 0.4
	var tw := l.create_tween().set_parallel()
	tw.tween_property(l, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "global_position:y", at.y + 1.6, 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(l, "modulate:a", 0.0, 0.4).set_delay(1.1)
	tw.tween_property(l, "outline_modulate:a", 0.0, 0.4).set_delay(1.1)
	tw.chain().tween_callback(l.queue_free)
	tw.tween_property(l, "modulate:a", 0.0, 0.9).set_delay(0.3)
	tw.chain().tween_callback(l.queue_free)
	return l


# --- Juice ------------------------------------------------------------------

## Each effect's shader is compiled the first time it's drawn, which froze the
## game for ~70 ms on the first loop shout, landing puff, melt or sugar rush.
## So draw them all once, too small to see, as the first level starts.
func _warm_up() -> void:
	if _warmed or DisplayServer.get_name() == "headless" or not camera or not world:
		return
	_warmed = true
	var at := camera.global_position - camera.global_basis.z * CAM_BACK
	var parts: Array[CPUParticles3D] = [burst(at, [Palette.PINK], 4, 1.0), dust(at, 0.3)]
	for extra in [Ball.make_trail(), Ball.make_bubbles(0.5)]:
		world.add_child(extra)
		extra.global_position = at
		extra.one_shot = true
		extra.emitting = true
		parts.append(extra)
	# Small enough not to see, big enough not to be culled.
	for p in parts:
		p.scale_amount_min = 0.03
		p.scale_amount_max = 0.03
	var goo := MeshInstance3D.new()
	goo.mesh = Palette.sphere(0.5)
	goo.material_override = Ball.goo_material()
	world.add_child(goo)
	goo.global_position = at
	goo.scale = Vector3.ONE * 0.03
	# Every letter of the shouts, so their glyphs are drawn into the font atlas too.
	var l := _popup("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789!-", at, CandyText.PASTELS[2], 1.3)
	l.pixel_size = 0.00001
	get_tree().create_timer(0.5).timeout.connect(func() -> void:
		for n: Node in parts + [goo]:
			if is_instance_valid(n):
				n.queue_free())


func burst(pos: Vector3, colors: Array, amount: int, speed: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var mesh := Palette.sphere(0.08)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.3
	mesh.material = mat
	p.mesh = mesh
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = 1.2
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -14, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.5
	var offsets := PackedFloat32Array()
	var cols := PackedColorArray()
	for i in colors.size():
		offsets.append(float(i) / colors.size())
		cols.append(colors[i])
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	g.offsets = offsets
	g.colors = cols
	p.color_initial_ramp = g
	world.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)
	return p


func show_message(text: String, duration: float = 0.0) -> void:
	hud.show_message(text, duration)


# --- Setup ------------------------------------------------------------------

func _setup_input() -> void:
	var keys := {
		"up": [KEY_W, KEY_UP],
		"down": [KEY_S, KEY_DOWN],
		"left": [KEY_A, KEY_LEFT],
		"right": [KEY_D, KEY_RIGHT],
		"restart": [KEY_R],
		"pause": [KEY_ESCAPE, KEY_P],
	}
	var axes := {
		"up": [JOY_AXIS_LEFT_Y, -1.0],
		"down": [JOY_AXIS_LEFT_Y, 1.0],
		"left": [JOY_AXIS_LEFT_X, -1.0],
		"right": [JOY_AXIS_LEFT_X, 1.0],
	}
	for action: String in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.2)
		for k: Key in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
		if axes.has(action):
			var jm := InputEventJoypadMotion.new()
			jm.axis = axes[action][0]
			jm.axis_value = axes[action][1]
			InputMap.action_add_event(action, jm)
		if action in ["restart", "pause"]:
			var jb := InputEventJoypadButton.new()
			jb.button_index = JOY_BUTTON_BACK if action == "restart" else JOY_BUTTON_START
			InputMap.action_add_event(action, jb)


func _setup_environment() -> void:
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = SkyShader
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#FFF1F6")
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.6
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.15
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("#F6D5E6")
	env.fog_depth_begin = CAM_BACK + 5.0
	env.fog_depth_end = CAM_BACK + 50.0
	env.fog_density = 0.6
	env.fog_sky_affect = 0.0
	Settings.match_renderer(env, self)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_env = env

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, 25.0, 0.0)
	sun.light_color = Color("#FFF6EC")
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	add_child(sun)
	_sun = sun
	Settings.apply_graphics(_env, _sun)
	_aim_shadows(_sun)
	Settings.changed.connect(func() -> void:
		Settings.apply_graphics(_env, _sun)
		_aim_shadows(_sun))


## Shadow distance counts from the camera, which sits CAM_BACK away: the
## first split covers the empty space up to the scene, the second the scene.
static func _aim_shadows(sun: DirectionalLight3D) -> void:
	sun.directional_shadow_max_distance = CAM_BACK + 70.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = (CAM_BACK - 30.0) / (CAM_BACK + 70.0)


func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = Settings.camera_size()
	camera.far = CAM_BACK + 260.0
	camera.rotation_degrees = CAMERA_ROTATION
	add_child(camera)
	camera.make_current()
	tilt_shift = TiltShift.new()
	add_child(tilt_shift)


func _setup_hud() -> void:
	hud = Hud.new()
	add_child(hud)
	hud.stamp.connect(func() -> void: sfx.play("coin", -9.0, 0.1))
	hud.pause_action.connect(_on_pause_action)


# --- online race (see scripts/net.gd) ------------------------------------------------

func _pause_label() -> String:
	if net_race:
		return "Leave the race"
	return "Back to the editor" if test_mode else "Quit to menu"


func _toggle_net_menu() -> void:
	_net_menu = not _net_menu
	if _net_menu:
		hud.show_pause(_pause_label(), true)
	else:
		hud.hide_pause()


## Where seat `slot` starts: side by side across the first stretch of track,
## nearest the middle first, only on solid ground at the start's height.
func _net_spawn(slot: int) -> Vector3:
	var start := ground(level.spawn) + Vector3.UP * 0.6
	if slot <= 0 or level.route.size() < 2:
		return start
	var a := level.tile_center_f(level.route[0])
	var b := a
	for k in range(1, level.route.size()):
		b = level.tile_center_f(level.route[k])
		if b.distance_to(a) > 1.0:
			break
	var fwd := (b - a).normalized()
	var side := Vector2(-fwd.y, fwd.x)
	var offsets := [0.0, 1.3, -1.3, 2.6, -2.6, 3.9, -3.9, 1.3, -1.3, 2.6, -2.6]
	var back := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, -1.4, -1.4, -1.4, -1.4]
	var used := 0
	for k in range(1, offsets.size()):
		var p: Vector2 = level.spawn + side * offsets[k] + fwd * back[k]
		var t := level.tile_at(p.x, p.y)
		if not level.is_tile_ground(t.x, t.y) or absf(level.height(p.x, p.y) - level.height(level.spawn.x, level.spawn.y)) > 0.05:
			continue
		used += 1
		if used == slot:
			return ground(p) + Vector3.UP * 0.6
	return start + Vector3(0, 1.2 * slot, 0)


## Online race start: hold the marble until GO, add the other players' marbles,
## tell the server we're ready.
func _net_setup() -> void:
	_net_wait = true
	_net_menu = false
	_fly_left = 0.0
	_count_left = 0.0
	ball.input_lock = 1.0e6
	_remotes.clear()
	_bots.clear()
	_bot_done.clear()
	_bot_tags.clear()
	_race_clock = 0.0
	for id in Net.race_ids():
		if id == Net.my_id():
			continue
		var p: Dictionary = Net.players[id]
		var at := _net_spawn(int(p.slot))
		var label := Net.name_of(id) + (" (bot)" if p.get("bot", false) else "")
		if p.get("bot", false) and int(p.get("owner", 0)) == Net.my_id():
			# Our bot: the licorice AI racing in our world, a little slower or
			# faster each so they spread out.
			var bot: Rival = SCENES.rival.instantiate()
			bot.level = level
			bot.position = at
			bot.cruise *= [0.9, 1.0, 0.95, 1.05, 0.92][absi(id) % 5]
			world.add_child(bot)
			Palette.tint(bot, Net.color_of(id))
			_bot_tags[id] = RemoteMarble.name_tag(bot, label, Net.color_of(id))
			bot.set("_wait", 1.0e6)
			_bots[id] = bot
			continue
		var r := RemoteMarble.new()
		r.setup(id, label, Net.color_of(id))
		r.position = at
		world.add_child(r)
		_remotes[id] = r
	Net.report_loaded()


func _net_go() -> void:
	if not _net_wait:
		return
	_net_wait = false
	_count_left = COUNT_TIME
	_count_shown = ""
	ball.input_lock = COUNT_TIME
	for id: int in _bots:
		_bots[id].set("_wait", COUNT_TIME)


func _net_state(id: int, pos: Vector3, vel: Vector3, alive: bool, progress: float) -> void:
	var r: RemoteMarble = _remotes.get(id)
	if r and is_instance_valid(r):
		r.push(pos, vel, alive, progress)


func _net_finish_update(id: int, _time: float) -> void:
	if id != Net.my_id():
		var place := Net.finish_order.find(id) + 1
		cheer("%s %s!" % [Net.name_of(id).to_upper(), _ordinal(place).to_upper()], ball.global_position + Vector3.UP * 2.0)
		return
	var mine := Net.finish_order.find(id) + 1
	hud.show_results({title = "You finished %s!" % _ordinal(mine), time = level_time,
		info = "Waiting for the others...", buttons = [["Leave race", "quit"]], confetti = mine == 1})


func _net_results(rows: Array) -> void:
	var series := Net.rounds > 1
	var final := series and Net.last_round()
	var board := []
	var me := -1
	for k in rows.size():
		var r: Dictionary = rows[k]
		var who: String = r.name + (" (bot)" if r.get("bot", false) else "")
		var pts := int(r.get("points", 0))
		if final:
			board.append([who, "%d pts" % int(r.get("total", 0)), "+%d" % pts if pts > 0 else ""])
		elif series:
			board.append([who, r.time, "+%d  (%d pts)" % [pts, int(r.get("total", 0))]])
		else:
			board.append([who, r.time])
		if int(r.id) == Net.my_id():
			me = k
	var winner: Dictionary = rows[0] if not rows.is_empty() else {}
	var title := "Race over"
	if final and not winner.is_empty():
		title = "You win the series!" if int(winner.id) == Net.my_id() else "%s wins the series!" % winner.name
	elif not winner.is_empty() and float(winner.time) >= 0.0:
		title = "You win!" if int(winner.id) == Net.my_id() else "%s wins!" % winner.name
	if series and not final:
		title = "Race %d of %d:  %s" % [Net.round_no + 1, Net.rounds, title]
	hud.show_results({title = title, board_title = "STANDINGS" if final else "RESULTS", board = board,
		highlight = me, buttons = [["Leave", "quit"]], confetti = me == 0,
		info = "Next race in a few seconds" if series and not final else "Back to the lobby in a few seconds"})


func _net_status() -> void:
	if not Net.is_online() and net_race:
		hud.sticky = "Lost the connection to the server.  Esc  back to the menu"
		show_message(hud.sticky)
		_net_wait = false
		if _count_left <= 0.0 and level_time <= 0.0:
			_count_left = COUNT_TIME
			ball.input_lock = COUNT_TIME


## Sends our marble about 20 times a second.
func _net_tick(delta: float) -> void:
	_net_send -= delta
	if _net_send > 0.0 or ball == null:
		return
	_net_send = 1.0 / Net.STATE_RATE
	var p := Vector2(ball.global_position.x, ball.global_position.z)
	var progress := 1.0e6 if finished else LevelBase.route_progress(_route_world, p)
	Net.send_state(ball.global_position, ball.linear_velocity, ball.alive and ball.visible, progress)
	for id: int in _bots:
		var bot: Rival = _bots[id]
		if not is_instance_valid(bot):
			continue
		if bot.finished and not _bot_done.has(id) and not _net_wait:
			_bot_done[id] = true
			Net.report_bot_finish(id, _race_clock)
		var bp := Vector2(bot.global_position.x, bot.global_position.z)
		Net.send_bot_state(id, bot.global_position, bot.linear_velocity, bot.alive and bot.visible,
			1.0e6 if bot.finished else LevelBase.route_progress(_route_world, bp))


## Our place: finishers in finishing order, then everyone else by how far
## along the track they are.
func _net_place() -> String:
	var me := Net.my_id()
	if Net.finish_order.has(me):
		return _ordinal(Net.finish_order.find(me) + 1)
	var mine := LevelBase.route_progress(_route_world, Vector2(ball.global_position.x, ball.global_position.z))
	var ahead := Net.finish_order.size()
	for id: int in _remotes:
		if Net.finish_order.has(id):
			continue
		var r: RemoteMarble = _remotes[id]
		if is_instance_valid(r) and r.progress > mine:
			ahead += 1
	for id: int in _bots:
		var bot: Rival = _bots[id]
		if Net.finish_order.has(id) or not is_instance_valid(bot):
			continue
		if LevelBase.route_progress(_route_world, Vector2(bot.global_position.x, bot.global_position.z)) > mine:
			ahead += 1
	return _ordinal(ahead + 1)


static func _ordinal(n: int) -> String:
	var suffix := "th"
	if n % 100 < 11 or n % 100 > 13:
		suffix = {1: "st", 2: "nd", 3: "rd"}.get(n % 10, "th")
	return "%d%s" % [n, suffix]
