extends SceneTree
# Renders the pictures of the website from the real scenes of XRCade. Start it with render.ps1.

const SUPERSAMPLE := 2
const SETTLE_MS := 3000
const ARCADE := "res://Scenes/Worlds/arcade_room.tscn"
const SCENES := {"ring": "res://mods/ring/ring_cab.tscn", "washer": "res://mods/washer/washer_cab.tscn"}
const RING_LED_CELLS := 240
const PAIR_GAP := 0.35

var _lit := false
var _out := ""


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--game-phase="):
			_lit = true
	run()


func run() -> void:
	await process_frame
	await shot("room-front", Vector2i(2400, 1350), {"washer": "Left", "ring": "Right"}, Vector3(0, 1.6, 4.0), 1.42, 44.0)
	await shot("room-ring", Vector2i(1600, 2000), {"ring": "Middle"}, Vector3(0, 1.42, 2.3), 1.42, 46.0)
	await shot("pair", Vector2i(2400, 1350), {"washer": "Middle", "ring": "Middle"}, Vector3(0, 2.6, 3.9), 1.42, 35.0)
	quit()


func shot(name: String, size: Vector2i, spots: Dictionary, eye: Vector3, target_height: float, fov: float) -> void:
	var view := SubViewport.new()
	view.size = size * SUPERSAMPLE
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var room := load(ARCADE).instantiate() as Node3D
	view.add_child(room)
	set_glow(room)
	var cabinets := {}
	for id in spots:
		var cabinet := load(SCENES[id]).instantiate() as Node3D
		cabinet.set_meta("xrcade_cabinet_id", id)
		view.add_child(cabinet)
		cabinet.global_transform = (room.get_node("Spots/" + spots[id]) as Node3D).global_transform
		cabinets[id] = cabinet
	if name == "pair":
		stand_together(cabinets["washer"], cabinets["ring"])
	if _lit and cabinets.has("ring"):
		light_ring(cabinets["ring"])
	var camera := Camera3D.new()
	camera.fov = fov
	view.add_child(camera)
	camera.look_at_from_position(eye, Vector3(0, target_height, -1.52), Vector3.UP)
	camera.current = true
	await save(view, name + ("-lit" if _lit else ""), size)


func set_glow(room: Node3D) -> void:
	var holder := room.find_child("WorldEnvironment", true, false) as WorldEnvironment
	var environment: Environment = holder.environment.duplicate()
	environment.glow_enabled = true
	environment.glow_intensity = 1.2
	environment.glow_hdr_threshold = 0.9
	environment.glow_bloom = 0.12
	holder.environment = environment


# Side by side, the two together centred below the sign.
func stand_together(left: Node3D, right: Node3D) -> void:
	var a := bounds(left)
	var b := bounds(right)
	var half := (a.size.x + PAIR_GAP + b.size.x) * 0.5
	left.position.x += -half - a.position.x
	right.position.x += half - b.end.x


func bounds(node: Node3D) -> AABB:
	var box := AABB()
	for mesh in node.find_children("*", "MeshInstance3D", true, false):
		if not mesh.is_visible_in_tree() or mesh.mesh == null:
			continue
		var part: AABB = mesh.global_transform * mesh.get_aabb()
		box = part if box.size == Vector3.ZERO else box.merge(part)
	return box


# Without a running game no light data arrives, so the cabinet's own touch feedback lights every cell.
func light_ring(cabinet: Node3D) -> void:
	for cell in range(1, RING_LED_CELLS + 1):
		cabinet.get_node("RingLights").call("on_touch", cell, true)


func save(view: SubViewport, name: String, size: Vector2i) -> void:
	var end := Time.get_ticks_msec() + SETTLE_MS
	while Time.get_ticks_msec() < end:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := view.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	image.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
	if image.save_png(_out.path_join(name + ".png")) != OK:
		push_error("Cannot write " + name)
	view.queue_free()
	await view.tree_exited
