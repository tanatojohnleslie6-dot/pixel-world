extends Node2D

const WORLD_W := 128
const WORLD_H := 80
const TILE := 8

const COL_WATER = Color("#3278a8")
const COL_GRASS = Color("#71b64a")
const COL_FOREST = Color("#397a45")
const COL_DESERT = Color("#d4b45a")
const COL_SNOW = Color("#dce7e8")
const COL_MOUNTAIN = Color("#77746a")

var terrain: Array = []
var terrain_image := Image.create(WORLD_W, WORLD_H, false, Image.FORMAT_RGB8)
var terrain_texture: ImageTexture
var terrain_sprite := Sprite2D.new()
var creatures: Array = []
var buildings: Array = []
var particles: Array = []
var rng := RandomNumberGenerator.new()
var zoom_speed := 0.1
var speed_index := 1
var speeds := [0.0, 1.0, 2.0, 4.0]
var selected_power := "Human"
var paused := false
var world_time := 0.0
var day := 1
var ui: Control

func _ready():
	rng.seed = 1227
	generate_world()
	terrain_texture = ImageTexture.create_from_image(terrain_image)
	terrain_sprite.texture = terrain_texture
	terrain_sprite.centered = false
	terrain_sprite.scale = Vector2(TILE, TILE)
	add_child(terrain_sprite)
	build_ui()
	spawn_kingdom(18, 18)

func _process(delta: float) -> void:
	world_time += delta * speeds[speed_index] if not paused else 0.0
	if world_time >= day * 30.0:
		day += 1
	if not paused:
		for creature in creatures:
			if is_instance_valid(creature): creature.update(delta * speeds[speed_index])
		update_particles(delta)
	update_ui()

func _unhandled_input(event: InputEvent) -> void:
	var camera := get_viewport().get_camera_2d()
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera.zoom *= 1.1
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera.zoom /= 1.1
		elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			use_power(event.position)
	if event is InputEventKey:
		if event.pressed and event.keycode == KEY_ESCAPE:
			selected_power = "Human"

func use_power(screen_pos: Vector2) -> void:
	var camera := get_viewport().get_camera_2d()
	var world_pos := (screen_pos - get_viewport().get_visible_rect().size * 0.5) / camera.zoom + camera.global_position
	var tx := int(world_pos.x / TILE)
	var ty := int(world_pos.y / TILE)
	if tx < 0 or ty < 0 or tx >= WORLD_W or ty >= WORLD_H:
		return
	match selected_power:
		"Human", "Elf", "Orc", "Wolf", "Dragon", "Zombie":
			spawn_creature(tx * TILE + TILE/2, ty * TILE + TILE/2, selected_power)
		"Fire":
			fire_power(tx, ty)
		"Rain":
			rain_power(tx, ty)
		"Lightning":
			lightning_power(tx, ty)
		"Heal":
			heal_power(tx, ty)
		"Forest":
			set_area(tx, ty, 2, "forest")
		"Mountain":
			set_area(tx, ty, 3, "mountain")
		"Ocean":
			set_area(tx, ty, 4, "water")

func generate_world() -> void:
	terrain.resize(WORLD_H)
	for y in WORLD_H:
		terrain[y] = []
		terrain[y].resize(WORLD_W)
		for x in WORLD_W:
			var nx := float(x) / WORLD_W - 0.5
			var ny := float(y) / WORLD_H - 0.5
			var ocean := sqrt(nx*nx + ny*ny)
			var noise := sin(x * 0.11) * 0.12 + cos(y * 0.09) * 0.10 + sin((x+y) * 0.035) * 0.14
			noise += rng.randf_range(-0.08, 0.08)
			var type := "grass"
			if ocean + noise > 0.50:
				type = "water"
			elif ny < -0.36:
				type = "snow"
			elif abs(nx) > 0.38:
				type = "desert"
			elif sin(x*0.07+y*0.12) > 0.72:
				type = "mountain"
			elif rng.randf() < 0.16:
				type = "forest"
			terrain[y][x] = type
			terrain_image.set_pixel(x, y, terrain_color(type))

func terrain_color(type: String) -> Color:
	match type:
		"water": return COL_WATER
		"forest": return COL_FOREST
		"desert": return COL_DESERT
		"snow": return COL_SNOW
		"mountain": return COL_MOUNTAIN
		_: return COL_GRASS

func set_area(cx: int, cy: int, radius: int, type: String) -> void:
	for y in range(max(0, cy-radius), min(WORLD_H, cy+radius+1)):
		for x in range(max(0, cx-radius), min(WORLD_W, cx+radius+1)):
			if Vector2(x-cx, y-cy).length() <= radius:
				terrain[y][x] = type
				terrain_image.set_pixel(x,y,terrain_color(type))
	terrain_texture.update(terrain_image)

func spawn_creature(px: float, py: float, species: String) -> void:
	var c := Creature.new()
	c.setup(px, py, species, rng)
	add_child(c)
	creatures.append(c)

func spawn_kingdom(cx: int, cy: int) -> void:
	for i in 6:
		var ox := rng.randi_range(-5, 5)
		var oy := rng.randi_range(-5, 5)
		spawn_creature((cx+ox)*TILE, (cy+oy)*TILE, "Human")
	for i in 3:
		var b := Building.new()
		b.setup((cx+i*4)*TILE, (cy+rng.randi_range(-3,3))*TILE)
		add_child(b)
		buildings.append(b)

func fire_power(tx: int, ty: int) -> void:
	for y in range(max(0,ty-2),min(WORLD_H,ty+3)):
		for x in range(max(0,tx-2),min(WORLD_W,tx+3)):
			if terrain[y][x] == "forest": set_area(x,y,1,"grass")
			if rng.randf()<0.5: create_burst((x*TILE)+4,(y*TILE)+4,Color.ORANGE_RED)

func rain_power(tx: int, ty: int) -> void:
	for i in 35:
		create_burst((tx+rng.randi_range(-8,8))*TILE,(ty+rng.randi_range(-8,8))*TILE,Color.CYAN)

func lightning_power(tx: int, ty: int) -> void:
	create_burst(tx*TILE+4,ty*TILE+4,Color.YELLOW)
	for c in creatures:
		if is_instance_valid(c) and c.position.distance_to(Vector2(tx*TILE,ty*TILE)) < 28:
			c.health -= 25

func heal_power(tx: int, ty: int) -> void:
	for c in creatures:
		if is_instance_valid(c) and c.position.distance_to(Vector2(tx*TILE,ty*TILE)) < 45:
			c.health = c.max_health
			create_burst(c.position.x,c.position.y,Color.LIME_GREEN)

func create_burst(px: float, py: float, color: Color) -> void:
	var p := CPUParticles2D.new()
	p.position = Vector2(px,py)
	p.amount = 12
	p.lifetime = 0.6
	p.one_shot = true
	p.explosiveness = 0.8
	p.gravity = Vector2.ZERO
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 5
	p.scale_amount_min = 1
	p.scale_amount_max = 2
	p.color = color
	add_child(p)
	p.emitting = true
	particles.append(p)

func update_particles(_delta: float) -> void:
	for i in range(particles.size()-1,-1,-1):
		if is_instance_valid(particles[i]) and particles[i].one_shot and particles[i].time_left == 0:
			particles[i].queue_free(); particles.remove_at(i)

func build_ui() -> void:
	var camera := Camera2D.new()
	camera.position = Vector2(WORLD_W*TILE/2,WORLD_H*TILE/2)
	camera.zoom = Vector2(1.2,1.2)
	camera.make_current()
	add_child(camera)

	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(ui)

	var top := PanelContainer.new()
	top.position = Vector2(0,0)
	top.size = Vector2(1280,42)
	ui.add_child(top)
	var top_label := Label.new()
	top_label.position = Vector2(16,10)
	top_label.text = " PIXEL WORLD  |  Population: 0  |  Day: 1  |  Speed: 1x"
	top_label.name = "TopLabel"
	ui.add_child(top_label)

	var panel := PanelContainer.new()
	panel.position = Vector2(10,52)
	panel.size = Vector2(190,520)
	ui.add_child(panel)

	var box := VBoxContainer.new()
	box.position = Vector2(18,62)
	box.size = Vector2(174,500)
	ui.add_child(box)
	add_ui_label(box,"CREATURES")
	for label in ["Human","Elf","Orc","Wolf","Dragon","Zombie"]:
		add_ui_button(box,label)
	add_ui_label(box,"GOD POWERS")
	for label in ["Fire","Lightning","Rain","Heal","Forest","Mountain","Ocean"]:
		add_ui_button(box,label)

	var stats := Label.new()
	stats.position = Vector2(1060,52)
	stats.size = Vector2(210,180)
	stats.name = "StatsLabel"
	stats.text = "WORLD STATS\nCreatures: 0\nBuildings: 0\nTerrain tiles: 10240"
	ui.add_child(stats)

	add_ui_button_bottom("PAUSE",Vector2(12,650),func(): paused = !paused)
	add_ui_button_bottom("SPEED",Vector2(88,650),func(): speed_index=(speed_index+1)%speeds.size())
	add_ui_button_bottom("SAVE",Vector2(164,650),func(): save_world())
	add_ui_button_bottom("LOAD",Vector2(240,650),func(): load_world())

func add_ui_label(parent: Node, text: String) -> void:
	var l := Label.new(); l.text=text; parent.add_child(l)

func add_ui_button(parent: Node, text: String) -> void:
	var b := Button.new(); b.text=text; b.custom_minimum_size=Vector2(150,28)
	b.pressed.connect(func(): selected_power=text)
	parent.add_child(b)

func add_ui_button_bottom(text: String, pos: Vector2, callback: Callable) -> void:
	var b := Button.new(); b.text=text; b.position=pos; b.size=Vector2(68,32); b.pressed.connect(callback); ui.add_child(b)

func update_ui() -> void:
	var alive := 0
	for c in creatures:
		if is_instance_valid(c) and c.health > 0: alive += 1
	var top_label = ui.find_child("TopLabel",true,false)
	if top_label:
		top_label.text = " PIXEL WORLD  |  Population: %d  |  Day: %d  |  Speed: %sx  |  Power: %s" % [alive,day,("STOP" if paused else str(speeds[speed_index])),selected_power]
	var stats = ui.find_child("StatsLabel",true,false)
	if stats:
		stats.text = "WORLD STATS\nCreatures: %d\nBuildings: %d\nTerrain tiles: %d" % [alive,buildings.size(),WORLD_W*WORLD_H]

func save_world() -> void:
	var data := {"day":day,"terrain":terrain,"speed_index":speed_index}
	var file := FileAccess.open("user://pixel_world.save",FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()

func load_world() -> void:
	if not FileAccess.file_exists("user://pixel_world.save"):
		return
	var file := FileAccess.open("user://pixel_world.save",FileAccess.READ)
	var data: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(data)==TYPE_DICTIONARY:
		day=data.get("day",1)
		speed_index=data.get("speed_index",1)
		if data.has("terrain"):
			terrain=data["terrain"]
			for y in WORLD_H:
				for x in WORLD_W:
					terrain_image.set_pixel(x,y,terrain_color(terrain[y][x]))
			terrain_texture.update(terrain_image)

class Creature:
	extends Node2D
	var species := "Human"
	var health := 100.0
	var max_health := 100.0
	var hunger := 100.0
	var age := 1.0
	var velocity := Vector2.ZERO
	var timer := 0.0
	var rng: RandomNumberGenerator
	var sprite := Sprite2D.new()
	var shadow := Sprite2D.new()
	var image := Image.create(8,8,false,Image.FORMAT_RGBA8)

	func setup(px: float, py: float, type_name: String, random: RandomNumberGenerator) -> void:
		position=Vector2(px,py)
		species=type_name
		rng=random
		max_health=160.0 if species=="Dragon" else 100.0
		health=max_health
		create_pixel_art()
		shadow.texture=ImageTexture.create_from_image(make_shadow())
		shadow.centered=true
		shadow.position=Vector2(0,4)
		add_child(shadow)
		create_sprite()

	func create_sprite() -> void:
		sprite.texture=ImageTexture.create_from_image(image)
		sprite.centered=true
		sprite.scale=Vector2(1,1)
		add_child(sprite)

	func make_shadow() -> Image:
		var im:=Image.create(8,3,false,Image.FORMAT_RGBA8)
		im.fill(Color(0,0,0,0.28))
		return im

	func create_pixel_art() -> void:
		image.fill(Color(0,0,0,0))
		var body:=Color.TAN
		match species:
			"Elf": body=Color("#8dcf8a")
			"Orc": body=Color("#6ca04a")
			"Wolf": body=Color("#a9a9a7")
			"Dragon": body=Color("#b44b45")
			"Zombie": body=Color("#78955e")
		var b=body
		for y in range(2,7):
			for x in range(2,6):
				if y<4: image.set_pixel(x,y,b)
				else: image.set_pixel(x,y,b.darkened(0.12))
		for x in [3,4]: image.set_pixel(x,1,Color.SADDLE_BROWN)
		if species=="Dragon":
			image.set_pixel(1,4,Color("#d2645c")); image.set_pixel(6,4,Color("#d2645c"))

	func update(delta: float) -> void:
		if health<=0:
			queue_free(); return
		age += delta/300.0
		hunger -= delta*0.8
		timer -= delta
		if timer<=0:
			timer=rng.randf_range(0.8,2.4)
			var angle=rng.randf()*TAU
			velocity=Vector2(cos(angle),sin(angle))*rng.randf_range(5,14)
		position += velocity*delta
		position.x=clamp(position.x,0,1024)
		position.y=clamp(position.y,0,640)
		if hunger<20: health-=delta*0.2
		if velocity.x<0: sprite.scale.x=-1 else sprite.scale.x=1

class Building:
	extends Node2D
	var level := 1
	var construction := 0.0
	var base_image := Image.create(24,20,false,Image.FORMAT_RGBA8)
	var sprite := Sprite2D.new()

	func setup(px: float, py: float) -> void:
		position=Vector2(px,py)
		build_sprite()

	func build_sprite() -> void:
		base_image.fill(Color(0,0,0,0))
		for y in range(8,19):
			for x in range(3,21): base_image.set_pixel(x,y,Color("#9b663d"))
		for y in range(3,9):
			for x in range(2+y/5,22-y/5): base_image.set_pixel(x,y,Color("#b85d42"))
		for y in range(12,19):
			for x in range(10,14): base_image.set_pixel(x,y,Color("#65402c"))
		for y in range(9,13):
			for x in range(16,20): base_image.set_pixel(x,y,Color("#79b6c8"))
		sprite.texture=ImageTexture.create_from_image(base_image)
		sprite.centered=true
		add_child(sprite)
