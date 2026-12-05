class_name Decor
extends StaticBody3D
## Decoration (Blender models) with a thin collider so the ball bumps it.
## The floating candies are also pickups with a random effect (main.gd
## candy()) that come back after a while.

const RESPAWN := 15.0

## Model name in models/. lollipop, tree and bear stand on the ground; the
## candies (gumdrop, golden_cupcake, heart_candy, ...) float and spin.
@export var kind := "lollipop"
## cane_rail only: rail length along local x (world units).
@export var length := 4.0

var _floaty: Node3D
var _eaten := false
var _t := 0.0


func _ready() -> void:
	if kind == "ruin_wall":
		_build_ruin_wall()
		return
	if kind == "waterfall":
		_build_waterfall()
		return
	if kind == "cane_rail":
		_build_cane_rail()
		return
	var shape := CylinderShape3D.new()
	shape.radius = 0.12 if kind == "lollipop" else 0.45
	shape.height = 1.4
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position.y = 0.7
	add_child(cs)
	if kind not in ["lollipop", "tree", "bear"]:
		# Floating candy: still a little post to bump into (levels use them on
		# corners), and a pickup on touch (see main.gd candy()).
		var m := Palette.load_model(self, kind)
		if m:
			m.scale = Vector3.ONE * 1.6
			m.position.y = 1.0
			_floaty = m
			_t = randf() * TAU
		var area := Area3D.new()
		var ball_shape := SphereShape3D.new()
		ball_shape.radius = 0.75
		var acs := CollisionShape3D.new()
		acs.shape = ball_shape
		acs.position.y = 0.7
		area.add_child(acs)
		add_child(area)
		area.body_entered.connect(_on_touched)
		return
	if has_node("Model") or Palette.load_model(self, kind) != null:
		return
	# Fallback placeholders.
	match kind:
		"lollipop":
			Palette.add_mesh(self, Palette.cylinder(0.05, 0.05, 1.3), Palette.CREAM, Vector3(0, 0.65, 0))
			Palette.add_mesh(self, Palette.cylinder(0.45, 0.45, 0.14), Palette.PINK, Vector3(0, 1.5, 0), Vector3(90, 0, 0))
		_:
			Palette.add_mesh(self, Palette.cylinder(0.12, 0.16, 0.6), Palette.CREAM, Vector3(0, 0.3, 0))
			Palette.add_mesh(self, Palette.sphere(0.55), Palette.MINT.darkened(0.1), Vector3(0, 0.9, 0))


## A crumbling wall of pastel sugar cubes, 3 units long along local x, with
## fallen cubes at its foot. Solid: the marble bounces off it.
const SUGAR := [Palette.CREAM, Palette.CREAM, Palette.PINK, Palette.MINT, Palette.LEMON]


func _build_ruin_wall() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(global_position) if is_inside_tree() else 7
	var box := BoxShape3D.new()
	box.size = Vector3(3.0, 1.6, 0.4)
	var cs := CollisionShape3D.new()
	cs.shape = box
	cs.position.y = 0.8
	add_child(cs)
	var v := Node3D.new()
	v.name = "Model"
	add_child(v)
	var n := 6
	for k in n:
		var t := float(k) / (n - 1)
		var h := (0.45 + 1.6 * sin(t * PI)) * rng.randf_range(0.55, 1.0)
		var rows := maxi(1, int(h / 0.32))
		for r in rows:
			var x := -1.5 + k * 0.5 + 0.25 + (0.12 if r % 2 == 1 else 0.0)
			if r % 2 == 1 and k == n - 1:
				continue
			Palette.add_mesh(v, Palette.box(Vector3(0.47, 0.3, 0.38)), SUGAR[rng.randi() % SUGAR.size()],
				Vector3(x, r * 0.32 + 0.15, 0), Vector3(0, rng.randf_range(-3, 3), 0))
	for k in rng.randi_range(3, 5):
		var s := rng.randf_range(0.2, 0.34)
		Palette.add_mesh(v, Palette.box(Vector3(s * 1.4, s, s)), SUGAR[rng.randi() % SUGAR.size()],
			Vector3(rng.randf_range(-1.4, 1.4), s * 0.35, rng.randf_range(0.35, 0.8) * (1 if rng.randf() < 0.7 else -1)),
			Vector3(rng.randf_range(-25, 25), rng.randf_range(0, 360), rng.randf_range(-25, 25)))


## A peppermint-stick guard rail on little posts, `length` long along local x,
## centred on the node. Solid and low: it keeps the marble off a pit edge.
func _build_cane_rail() -> void:
	var box := BoxShape3D.new()
	box.size = Vector3(length, 0.9, 0.3)
	var cs := CollisionShape3D.new()
	cs.shape = box
	cs.position.y = 0.45
	add_child(cs)
	var v := Node3D.new()
	v.name = "Model"
	add_child(v)
	var bands := maxi(2, int(round(length / 0.35)))
	var w := length / bands
	for k in bands:
		var x := -length * 0.5 + (k + 0.5) * w
		Palette.add_mesh(v, Palette.cylinder(0.11, 0.11, w + 0.01), Palette.RASPBERRY if k % 2 == 0 else Palette.WHITE,
			Vector3(x, 0.62, 0), Vector3(0, 0, 90))
	var posts := maxi(2, int(round(length / 2.0)) + 1)
	for k in posts:
		var x := -length * 0.5 + 0.12 + (length - 0.24) * k / (posts - 1)
		Palette.add_mesh(v, Palette.cylinder(0.07, 0.09, 0.62), Palette.CREAM, Vector3(x, 0.31, 0))
		Palette.add_mesh(v, Palette.sphere(0.15), Palette.PINK, Vector3(x, 0.66, 0))


func _process(delta: float) -> void:
	if _floaty:
		_t += delta
		_floaty.rotation.y = _t * 1.2
		_floaty.position.y = 1.0 + sin(_t * 2.0) * 0.12


func _on_touched(body: Node3D) -> void:
	if _eaten or not body is Ball or body is Rival:
		return
	_eaten = true
	get_tree().call_group("game", "candy", kind, global_position + Vector3.UP, body)
	if _floaty:
		var tw := create_tween()
		tw.tween_property(_floaty, "scale", Vector3.ONE * 0.01, 0.15)
	await get_tree().create_timer(RESPAWN, false).timeout
	if _floaty:
		var tw := create_tween()
		tw.tween_property(_floaty, "scale", Vector3.ONE * 1.6, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_eaten = false


const WATERFALL_SHADER := """
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, unshaded;
uniform vec3 deep : source_color = vec3(0.95, 0.61, 0.75);
uniform vec3 foam : source_color = vec3(1.0, 0.95, 0.96);
varying float fall;

float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void vertex() { fall = UV.y; }
void fragment() {
	// Streaks rushing down, faster lower down, foam at the lip.
	float speed = 1.6 + fall * 1.2;
	float s1 = n(vec2(UV.x * 18.0, UV.y * 3.0 - TIME * speed));
	float s2 = n(vec2(UV.x * 41.0 + 3.0, UV.y * 7.0 - TIME * speed * 1.6));
	float streak = smoothstep(0.45, 0.85, s1 * 0.6 + s2 * 0.4);
	float lip = 1.0 - smoothstep(0.0, 0.12, fall);
	vec3 c = mix(deep, foam, clamp(streak * 0.7 + lip, 0.0, 1.0));
	float side = smoothstep(0.0, 0.12, UV.x) * smoothstep(1.0, 0.88, UV.x);
	float a = (0.45 + 0.45 * streak + 0.3 * lip) * side * (1.0 - smoothstep(0.45, 1.0, fall));
	ALBEDO = c;
	ALPHA = clamp(a, 0.0, 1.0);
}
"""


## Strawberry syrup pouring off a ledge: a curved, see-through sheet with
## streaks rushing down, froth at the lip, fading out below. Put it
## on the edge (local +z points out over the drop) with `y` at the ledge top.
## Decoration only: no collider.
func _build_waterfall() -> void:
	var w := 1.8
	var height := 16.0
	var rows := 24
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array[Vector3] = []
	for r in rows + 1:
		var t := float(r) / rows
		# Pours out over the lip, then drops nearly straight.
		var z := 0.9 * sqrt(t * height / 4.0)
		pts.append(Vector3(0, -t * height + 0.05, z))
	for r in rows:
		var a := pts[r]
		var b := pts[r + 1]
		var ta := float(r) / rows
		var tb := float(r + 1) / rows
		var v := [Vector3(-w / 2, a.y, a.z), Vector3(w / 2, a.y, a.z), Vector3(w / 2, b.y, b.z), Vector3(-w / 2, b.y, b.z)]
		var uv := [Vector2(0, ta), Vector2(1, ta), Vector2(1, tb), Vector2(0, tb)]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_uv(uv[idx])
			st.add_vertex(v[idx])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var sh := Shader.new()
	sh.code = WATERFALL_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

