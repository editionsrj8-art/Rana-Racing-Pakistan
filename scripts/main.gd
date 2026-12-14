extends Node3D

const ROAD_LENGTH := 360.0
const LANE_WIDTH := 3.5

var car: Node3D
var camera: Camera3D
var speed := 0.0
var steering := 0.0
var throttle := false
var braking := false
var steer_left := false
var steer_right := false
var hud_label: Label
var traffic: Array[Node3D] = []
var distance_km := 0.0
var crash_cooldown := 0.0
var selected_vehicle := "mehran"
var driving_started := false
var garage_status: Label
var mission_label: Label
var coins := 0
var best_distance := 0.0
var coin_pickups: Array[MeshInstance3D] = []
var mission_complete := false
var lives := 3
var is_paused := false
var game_over := false
var pause_panel: Control
var end_panel: Control

func _ready() -> void:
	_setup_lighting()
	_build_world()
	_build_landmarks()
	_build_city_details()
	_build_car()
	_build_traffic()
	_load_progress()
	_build_collectibles()
	_build_camera()
	_build_ui()

func _process(delta: float) -> void:
	if not driving_started or is_paused or game_over:
		return
	var target_speed := 24.0 if throttle else 0.0
	if braking:
		target_speed = 0.0
	speed = move_toward(speed, target_speed, (12.0 if braking else 5.0) * delta)
	var steer_input := float(steer_right) - float(steer_left)
	steering = move_toward(steering, steer_input, 3.5 * delta)
	car.position.x = clampf(car.position.x + steering * (3.0 + speed * 0.12) * delta, -5.0, 5.0)
	car.rotation.z = lerpf(car.rotation.z, -steering * 0.055, 5.0 * delta)
	car.position.z -= speed * delta
	distance_km += speed * delta / 1000.0
	best_distance = maxf(best_distance, distance_km)
	_update_collectibles()
	if distance_km >= 1.0 and not mission_complete:
		mission_complete = true
		coins += 100
		_save_progress()
	crash_cooldown = maxf(0.0, crash_cooldown - delta)
	for vehicle in traffic:
		vehicle.position.z += (8.0 + speed * 0.22) * delta
		if vehicle.position.z > car.position.z + 13.0:
			vehicle.position.z = car.position.z - randf_range(100.0, 290.0)
			vehicle.position.x = [-3.3, 0.0, 3.3][randi() % 3]
		if crash_cooldown == 0.0 and absf(vehicle.position.z - car.position.z) < 2.8 and absf(vehicle.position.x - car.position.x) < 1.9:
			speed = minf(speed, 5.0)
			lives -= 1
			crash_cooldown = 1.5
			if lives <= 0:
				game_over = true
				driving_started = false
				_show_end_screen()
	if car.position.z < -ROAD_LENGTH + 35.0:
		car.position.z = -5.0
	camera.position = camera.position.lerp(Vector3(car.position.x * 0.45, 5.2, car.position.z + 10.5), 4.0 * delta)
	camera.look_at(Vector3(car.position.x, 1.0, car.position.z - 5.0), Vector3.UP)
	camera.fov = lerpf(camera.fov, 72.0 + speed * 0.28, 2.0 * delta)
	hud_label.text = "RANA JAMEEL  |  LAHORE  |  SPEED: %d km/h  |  DISTANCE: %.2f km  |  COINS: %d" % [int(speed * 3.2), distance_km, coins]
	if is_instance_valid(mission_label):
		mission_label.text = ("MISSION COMPLETE! +100 COINS" if mission_complete else "MISSION: DRIVE 1.00 KM  |  %.2f / 1.00 KM" % distance_km) + "  |  BEST: %.2f KM" % best_distance

func _mat(color: Color, roughness := 0.85) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material

func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.position = pos
	mesh_instance.material_override = _mat(color)
	parent.add_child(mesh_instance)
	return mesh_instance

func _setup_lighting() -> void:
	# Bright daylight and ambient fill prevent unlit buildings from rendering black.
	var world_env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.12, 0.32, 0.58)
	sky_material.sky_horizon_color = Color(0.72, 0.82, 0.91)
	sky_material.ground_bottom_color = Color(0.16, 0.20, 0.17)
	sky_material.ground_horizon_color = Color(0.62, 0.68, 0.67)
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_sky_contribution = 0.45
	environment.tonemap_exposure = 1.05
	environment.adjustment_enabled = true
	environment.adjustment_saturation = 1.12
	environment.background_color = Color(0.55, 0.76, 0.92)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.72, 0.78, 0.86)
	environment.ambient_light_energy = 0.9
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world_env.environment = environment
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, -28.0, 0.0)
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 85.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)

func _build_world() -> void:
	var ground := MeshInstance3D.new()
	var ground_mesh := PlaneMesh.new()
	ground_mesh.size = Vector2(100, ROAD_LENGTH + 100)
	ground.mesh = ground_mesh
	ground.position = Vector3(0, -0.12, -ROAD_LENGTH / 2.0)
	ground.material_override = _mat(Color(0.20, 0.43, 0.22))
	add_child(ground)

	var road := MeshInstance3D.new()
	var road_mesh := BoxMesh.new()
	road_mesh.size = Vector3(11.0, 0.12, ROAD_LENGTH)
	road.mesh = road_mesh
	road.position = Vector3(0, -0.02, -ROAD_LENGTH / 2.0)
	road.material_override = _mat(Color(0.16, 0.17, 0.18))
	add_child(road)

	for side in [-1.0, 1.0]:
		_box(self, Vector3(0.18, 0.08, ROAD_LENGTH), Vector3(side * 5.1, 0.06, -ROAD_LENGTH / 2.0), Color.WHITE)
		for z in range(0, int(ROAD_LENGTH), 12):
			_box(self, Vector3(0.13, 0.04, 5.0), Vector3(0, 0.07, -float(z)), Color(0.95, 0.88, 0.55))
		for i in range(24):
			var zpos := -float(i) * 14.0 - 8.0
			var width := randf_range(4.0, 8.0)
			var height := randf_range(5.0, 15.0)
			var building := _box(self, Vector3(width, height, 8.0), Vector3(side * randf_range(9.0, 17.0), height / 2.0, zpos), [Color(0.72, 0.61, 0.48), Color(0.77, 0.73, 0.62), Color(0.55, 0.63, 0.66)][i % 3])
			building.name = "PakistaniStreetBuilding"
			# Front facade: warm shop shutters and repeated upper-floor windows.
			var facade_x := -side * (width / 2.0 + 0.035)
			for floor_index in range(3):
				for window_index in range(2):
					var wx := -width * 0.22 + float(window_index) * width * 0.44
					var wy := -height / 2.0 + 1.5 + float(floor_index) * 3.0
					if wy < height / 2.0 - 0.45:
						var pane := _box(building, Vector3(0.07, 1.05, 0.82), Vector3(facade_x, wy, wx), Color(0.12, 0.32, 0.43))
						pane.material_override = _mat(Color(0.12, 0.32, 0.43), 0.28)
			# Ground-floor storefront accent.
			var shop_band := _box(building, Vector3(0.09, 0.75, width * 0.72), Vector3(facade_x - side * 0.025, -height / 2.0 + 0.55, 0), [Color(0.72, 0.22, 0.08), Color(0.08, 0.34, 0.28), Color(0.78, 0.58, 0.12)][i % 3])
			# Architectural trim, balconies and rooftop water tanks add depth to the skyline.
			_box(building, Vector3(0.14, 0.16, width + 0.18), Vector3(facade_x - side * 0.04, height / 2.0 - 0.12, 0), Color(0.88, 0.82, 0.68))
			for balcony_index in range(2):
				var balcony_y := -height / 2.0 + 3.0 + float(balcony_index) * 4.0
				if balcony_y < height / 2.0 - 1.0:
					_box(building, Vector3(0.48, 0.10, width * 0.48), Vector3(facade_x - side * 0.20, balcony_y, 0), Color(0.72, 0.72, 0.68))
					_box(building, Vector3(0.07, 0.48, width * 0.48), Vector3(facade_x - side * 0.42, balcony_y + 0.25, 0), Color(0.30, 0.34, 0.34))
			_box(building, Vector3(0.42, 0.62, 0.62), Vector3(facade_x, height / 2.0 + 0.35, width * 0.28), Color(0.72, 0.70, 0.62))

	# Roadside trees
	# Roadside edge strips and a planted central divider detail.
	_box(self, Vector3(0.22, 0.10, ROAD_LENGTH), Vector3(-5.28, 0.08, -ROAD_LENGTH / 2.0), Color(0.92, 0.82, 0.56))
	_box(self, Vector3(0.22, 0.10, ROAD_LENGTH), Vector3(5.28, 0.08, -ROAD_LENGTH / 2.0), Color(0.92, 0.82, 0.56))
	# Raised roadside footpaths.
	for side in [-1.0, 1.0]:
		_box(self, Vector3(2.2, 0.22, ROAD_LENGTH), Vector3(side * 6.7, 0.0, -ROAD_LENGTH / 2.0), Color(0.62, 0.60, 0.55))

	# Street lamps along both sides.
	for i in range(16):
		for side in [-1.0, 1.0]:
			var lamp_z := -float(i) * 22.0 - 10.0
			_box(self, Vector3(0.12, 5.2, 0.12), Vector3(side * 8.1, 2.6, lamp_z), Color(0.22, 0.23, 0.24))
			_box(self, Vector3(0.85, 0.12, 0.22), Vector3(side * 7.75, 5.15, lamp_z), Color(0.88, 0.82, 0.60))

	for i in range(18):
		for side in [-1.0, 1.0]:
			var zpos := -float(i) * 18.0 - 12.0
			_box(self, Vector3(0.5, 2.2, 0.5), Vector3(side * 7.5, 1.1, zpos), Color(0.35, 0.22, 0.12))
			var crown := MeshInstance3D.new()
			var sphere := SphereMesh.new()
			sphere.radius = 1.5
			sphere.height = 3.0
			crown.mesh = sphere
			crown.position = Vector3(side * 7.5, 3.1, zpos)
			crown.material_override = _mat(Color(0.12, 0.38, 0.16))
			add_child(crown)


func _load_progress() -> void:
	var save := ConfigFile.new()
	if save.load("user://rana_racing_progress.cfg") == OK:
		coins = int(save.get_value("progress", "coins", 0))
		best_distance = float(save.get_value("progress", "best_distance", 0.0))

func _save_progress() -> void:
	var save := ConfigFile.new()
	save.set_value("progress", "coins", coins)
	save.set_value("progress", "best_distance", best_distance)
	save.save("user://rana_racing_progress.cfg")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_progress()

func _build_collectibles() -> void:
	for i in range(12):
		var pickup := MeshInstance3D.new()
		var coin_mesh := CylinderMesh.new()
		coin_mesh.top_radius = 0.48
		coin_mesh.bottom_radius = 0.48
		coin_mesh.height = 0.12
		pickup.mesh = coin_mesh
		pickup.rotation_degrees.x = 90.0
		pickup.position = Vector3([-3.3, 0.0, 3.3][i % 3], 1.15, -float(i) * 27.0 - 30.0)
		var gold := _mat(Color(1.0, 0.72, 0.08), 0.3)
		gold.metallic = 0.65
		pickup.material_override = gold
		add_child(pickup)
		coin_pickups.append(pickup)

func _update_collectibles() -> void:
	for pickup in coin_pickups:
		if absf(pickup.position.z - car.position.z) < 2.0 and absf(pickup.position.x - car.position.x) < 1.55:
			coins += 5
			pickup.position.z = car.position.z - randf_range(100.0, 260.0)
			pickup.position.x = [-3.3, 0.0, 3.3][randi() % 3]
			_save_progress()
		elif pickup.position.z > car.position.z + 12.0:
			pickup.position.z = car.position.z - randf_range(100.0, 260.0)
			pickup.position.x = [-3.3, 0.0, 3.3][randi() % 3]

func _build_landmarks() -> void:
	# Lahore-inspired mosque landmark with domes and minarets, built from lightweight meshes.
	var mosque := Node3D.new()
	mosque.position = Vector3(-18.0, 0.0, -165.0)
	add_child(mosque)
	_box(mosque, Vector3(12.0, 1.0, 7.0), Vector3(0, 0.5, 0), Color(0.78, 0.72, 0.58))
	_box(mosque, Vector3(10.0, 4.0, 5.0), Vector3(0, 2.5, 0), Color(0.82, 0.78, 0.67))
	_box(mosque, Vector3(10.4, 0.35, 5.4), Vector3(0, 4.55, 0), Color(0.18, 0.38, 0.28))
	for x in [-4.2, 4.2]:
		for z in [-1.5, 1.5]:
			var minaret := MeshInstance3D.new()
			var shaft := CylinderMesh.new()
			shaft.top_radius = 0.38
			shaft.bottom_radius = 0.58
			shaft.height = 8.0
			minaret.mesh = shaft
			minaret.position = Vector3(x, 4.0, z)
			minaret.material_override = _mat(Color(0.83, 0.79, 0.68))
			mosque.add_child(minaret)
			var cap := MeshInstance3D.new()
			var cap_mesh := SphereMesh.new()
			cap_mesh.radius = 0.72
			cap_mesh.height = 1.2
			cap.mesh = cap_mesh
			cap.position = Vector3(x, 8.5, z)
			cap.material_override = _mat(Color(0.16, 0.42, 0.29), 0.35)
			mosque.add_child(cap)
	var dome := MeshInstance3D.new()
	var dome_mesh := SphereMesh.new()
	dome_mesh.radius = 2.0
	dome_mesh.height = 2.7
	dome.mesh = dome_mesh
	dome.position = Vector3(0, 5.9, 0)
	dome.material_override = _mat(Color(0.17, 0.43, 0.30), 0.3)
	mosque.add_child(dome)
	# Decorative roadside market sign to establish a Pakistani city atmosphere.
	var sign := Node3D.new()
	sign.position = Vector3(7.8, 4.0, -95.0)
	add_child(sign)
	_box(sign, Vector3(0.16, 3.2, 0.16), Vector3(0, -2.0, 0), Color(0.22, 0.22, 0.20))
	_box(sign, Vector3(0.25, 1.25, 5.2), Vector3(-0.12, 0.2, 0), Color(0.02, 0.36, 0.22))

func _build_city_details() -> void:
	# Expanded Lahore street dressing: market fronts, signs, traffic signals and landmarks.
	for i in range(18):
		var zpos := -float(i) * 18.0 - 18.0
		for side in [-1.0, 1.0]:
			var stall := Node3D.new()
			stall.position = Vector3(side * 9.0, 0.0, zpos)
			add_child(stall)
			_box(stall, Vector3(1.8, 1.35, 2.3), Vector3(0, 0.72, 0), [Color(0.55,0.25,0.12), Color(0.12,0.36,0.25), Color(0.62,0.43,0.16)][i % 3])
			_box(stall, Vector3(2.15, 0.12, 2.6), Vector3(0, 1.48, 0), Color(0.78,0.13,0.08) if i % 2 == 0 else Color(0.05,0.34,0.22))
			_box(stall, Vector3(2.3, 0.10, 2.7), Vector3(0, 2.18, 0), Color(0.86,0.72,0.43))
			_box(stall, Vector3(0.10, 1.5, 0.10), Vector3(-0.95, 1.15, 0), Color(0.25,0.23,0.20))
			_box(stall, Vector3(0.10, 1.5, 0.10), Vector3(0.95, 1.15, 0), Color(0.25,0.23,0.20))
			# Warm shop display and signboard facing the road.
			_box(stall, Vector3(0.08, 0.55, 1.5), Vector3(-side * 0.94, 0.95, 0), Color(0.12,0.28,0.34))
			_box(stall, Vector3(0.12, 0.42, 1.9), Vector3(-side * 1.02, 1.95, 0), Color(0.02,0.30,0.18))
	# Recognizable Minar-e-Pakistan-inspired tower in the distant skyline.
	var minar := Node3D.new()
	minar.position = Vector3(22.0, 0.0, -292.0)
	add_child(minar)
	var base := MeshInstance3D.new()
	var base_mesh := CylinderMesh.new()
	base_mesh.top_radius = 4.0
	base_mesh.bottom_radius = 5.5
	base_mesh.height = 1.2
	base.mesh = base_mesh
	base.position.y = 0.6
	base.material_override = _mat(Color(0.72,0.68,0.57))
	minar.add_child(base)
	for tier in range(5):
		var tier_mesh := MeshInstance3D.new()
		var tower := CylinderMesh.new()
		tower.bottom_radius = 2.7 - float(tier) * 0.42
		tower.top_radius = 2.35 - float(tier) * 0.42
		tower.height = 3.2
		tier_mesh.mesh = tower
		tier_mesh.position.y = 2.8 + float(tier) * 3.0
		tier_mesh.material_override = _mat(Color(0.78,0.73,0.62))
		minar.add_child(tier_mesh)
	var spire := MeshInstance3D.new()
	var spire_mesh := CylinderMesh.new()
	spire_mesh.top_radius = 0.04
	spire_mesh.bottom_radius = 0.42
	spire_mesh.height = 5.0
	spire.mesh = spire_mesh
	spire.position.y = 23.0
	spire.material_override = _mat(Color(0.66,0.62,0.53))
	minar.add_child(spire)
	# Overhead Lahore direction board.
	var gantry := Node3D.new()
	gantry.position = Vector3(0, 0, -118.0)
	add_child(gantry)
	for x in [-5.8, 5.8]:
		_box(gantry, Vector3(0.22, 5.8, 0.22), Vector3(x, 2.9, 0), Color(0.22,0.24,0.24))
	_box(gantry, Vector3(12.0, 0.24, 0.25), Vector3(0, 5.5, 0), Color(0.22,0.24,0.24))
	_box(gantry, Vector3(5.0, 1.35, 0.18), Vector3(0, 4.55, -0.16), Color(0.02,0.34,0.22))
	# Signal lights at a city junction.
	for side in [-1.0, 1.0]:
		var signal := Node3D.new()
		signal.position = Vector3(side * 7.0, 0, -205.0)
		add_child(signal)
		_box(signal, Vector3(0.16, 4.8, 0.16), Vector3(0, 2.4, 0), Color(0.18,0.19,0.18))
		_box(signal, Vector3(0.55, 1.45, 0.42), Vector3(0, 4.65, 0), Color(0.08,0.08,0.08))
		for light_index in range(3):
			var lamp := MeshInstance3D.new()
			var lamp_mesh := SphereMesh.new()
			lamp_mesh.radius = 0.14
			lamp_mesh.height = 0.28
			lamp.mesh = lamp_mesh
			lamp.position = Vector3(0, 5.12 - float(light_index) * 0.45, -0.23)
			lamp.material_override = _mat([Color(0.85,0.08,0.04), Color(0.92,0.62,0.04), Color(0.08,0.68,0.18)][light_index], 0.25)
			signal.add_child(lamp)
	# A prominent studio-style title billboard for the game world.
	var billboard := Node3D.new()
	billboard.position = Vector3(-12.0, 0.0, -72.0)
	add_child(billboard)
	_box(billboard, Vector3(0.24, 7.0, 0.24), Vector3(0, 3.5, 0), Color(0.22,0.22,0.21))
	_box(billboard, Vector3(0.35, 3.0, 8.0), Vector3(0, 7.2, 0), Color(0.015,0.12,0.08))
	_box(billboard, Vector3(0.39, 0.12, 8.1), Vector3(0, 8.72, 0), Color(0.75,0.58,0.18))
	var brand := Label3D.new()
	brand.text = "RANA RACING PAKISTAN"
	brand.position = Vector3(0.22, 7.35, 0)
	brand.rotation.y = PI / 2.0
	brand.font_size = 72
	brand.pixel_size = 0.012
	brand.modulate = Color(0.55,1.0,0.68)
	billboard.add_child(brand)
	# Additional lane dividers for a clearer multi-lane road.
	for lane_x in [-3.55, 3.55]:
		for mark in range(24):
			_box(self, Vector3(0.09, 0.035, 4.0), Vector3(lane_x, 0.075, -float(mark) * 14.0 - 5.0), Color(0.86,0.84,0.72))

func _add_vehicle_wheels(parent: Node3D, wheelbase: float, width: float, radius: float) -> void:
	for x in [-width * 0.5, width * 0.5]:
		for z in [-wheelbase * 0.32, wheelbase * 0.32]:
			var wheel := MeshInstance3D.new()
			var cylinder := CylinderMesh.new()
			cylinder.top_radius = radius
			cylinder.bottom_radius = radius
			cylinder.height = 0.18
			wheel.mesh = cylinder
			wheel.position = Vector3(x, radius, z)
			wheel.rotation.z = PI / 2.0
			wheel.material_override = _mat(Color(0.035, 0.035, 0.04))
			parent.add_child(wheel)

func _make_pakistani_vehicle(vehicle_type: String, paint: Color) -> Node3D:
	var vehicle := Node3D.new()
	match vehicle_type:
		"mehran":
			_box(vehicle, Vector3(1.75, 0.62, 3.0), Vector3(0, 0.68, 0), paint)
			_box(vehicle, Vector3(1.48, 0.66, 1.55), Vector3(0, 1.27, 0.12), Color(0.12, 0.2, 0.24))
			_box(vehicle, Vector3(1.65, 0.12, 0.18), Vector3(0, 0.92, -1.52), Color(0.82, 0.82, 0.76))
			_add_vehicle_wheels(vehicle, 3.0, 1.82, 0.32)
		"rickshaw":
			_box(vehicle, Vector3(1.35, 0.5, 1.9), Vector3(0, 0.68, 0), Color(0.05, 0.48, 0.2))
			_box(vehicle, Vector3(1.42, 0.12, 1.95), Vector3(0, 1.05, 0.05), Color(0.88, 0.72, 0.12))
			_box(vehicle, Vector3(1.18, 0.58, 0.12), Vector3(0, 1.34, -0.72), Color(0.12, 0.18, 0.2))
			_box(vehicle, Vector3(0.12, 0.48, 0.12), Vector3(-0.55, 1.32, 0.72), Color(0.8, 0.8, 0.72))
			_box(vehicle, Vector3(0.12, 0.48, 0.12), Vector3(0.55, 1.32, 0.72), Color(0.8, 0.8, 0.72))
			_add_vehicle_wheels(vehicle, 1.9, 1.42, 0.3)
			var front_wheel := MeshInstance3D.new()
			var front_cylinder := CylinderMesh.new()
			front_cylinder.top_radius = 0.3
			front_cylinder.bottom_radius = 0.3
			front_cylinder.height = 0.18
			front_wheel.mesh = front_cylinder
			front_wheel.position = Vector3(0, 0.3, -1.02)
			front_wheel.rotation.z = PI / 2.0
			front_wheel.material_override = _mat(Color(0.035, 0.035, 0.04))
			vehicle.add_child(front_wheel)
		"bus":
			_box(vehicle, Vector3(2.15, 1.9, 5.7), Vector3(0, 1.15, 0), paint)
			_box(vehicle, Vector3(2.0, 0.82, 0.08), Vector3(0, 1.68, -2.88), Color(0.12, 0.22, 0.27))
			for window_z in [-1.8, -0.65, 0.5, 1.65]:
				_box(vehicle, Vector3(2.18, 0.72, 0.72), Vector3(0, 1.65, window_z), Color(0.12, 0.27, 0.34))
			_box(vehicle, Vector3(2.18, 0.18, 5.75), Vector3(0, 0.28, 0), Color(0.78, 0.12, 0.08))
			_add_vehicle_wheels(vehicle, 5.7, 2.18, 0.42)
		"truck":
			_box(vehicle, Vector3(2.0, 1.25, 3.6), Vector3(0, 0.95, 0.65), paint)
			_box(vehicle, Vector3(1.9, 1.25, 1.45), Vector3(0, 1.05, -1.75), Color(0.08, 0.28, 0.4))
			_box(vehicle, Vector3(1.7, 0.62, 0.08), Vector3(0, 1.45, -2.5), Color(0.12, 0.22, 0.27))
			_box(vehicle, Vector3(2.12, 0.2, 0.25), Vector3(0, 1.68, 0.6), Color(0.9, 0.68, 0.12))
			_add_vehicle_wheels(vehicle, 4.8, 2.12, 0.42)
		"bike":
			_box(vehicle, Vector3(0.42, 0.42, 0.9), Vector3(0, 0.92, 0), paint)
			_box(vehicle, Vector3(0.48, 0.35, 0.52), Vector3(0, 1.25, 0.18), Color(0.08, 0.1, 0.12))
			for wheel_z in [-0.78, 0.78]:
				var bike_wheel := MeshInstance3D.new()
				var bike_cylinder := CylinderMesh.new()
				bike_cylinder.top_radius = 0.34
				bike_cylinder.bottom_radius = 0.34
				bike_cylinder.height = 0.14
				bike_wheel.mesh = bike_cylinder
				bike_wheel.position = Vector3(0, 0.34, wheel_z)
				bike_wheel.rotation.z = PI / 2.0
				bike_wheel.material_override = _mat(Color(0.025, 0.025, 0.03))
				vehicle.add_child(bike_wheel)
			_box(vehicle, Vector3(0.9, 0.07, 0.07), Vector3(0, 1.52, -0.48), Color(0.72, 0.72, 0.72))
	_add_pakistan_flag(vehicle)
	return vehicle

func _build_traffic() -> void:
	var vehicle_types := ["mehran", "rickshaw", "bus", "truck", "bike", "mehran", "rickshaw"]
	var colors := [Color(0.82, 0.82, 0.76), Color(0.78, 0.12, 0.08), Color(0.88, 0.72, 0.12), Color(0.12, 0.32, 0.68), Color(0.12, 0.48, 0.24), Color(0.72, 0.72, 0.72), Color(0.08, 0.42, 0.2)]
	for i in range(vehicle_types.size()):
		var vehicle := _make_pakistani_vehicle(vehicle_types[i], colors[i])
		vehicle.position = Vector3([-3.3, 0.0, 3.3][i % 3], 0.0, -float(i) * 42.0 - 55.0)
		add_child(vehicle)
		traffic.append(vehicle)

func _add_pakistan_flag(parent: Node3D) -> void:
	_box(parent, Vector3(0.07, 0.9, 0.07), Vector3(0, 1.85, 0), Color(0.78, 0.78, 0.78))
	_box(parent, Vector3(0.9, 0.52, 0.035), Vector3(0.43, 2.35, 0), Color(0.0, 0.42, 0.18))
	_box(parent, Vector3(0.16, 0.52, 0.04), Vector3(0.06, 2.35, -0.01), Color.WHITE)

func _build_car() -> void:
	car = _make_pakistani_vehicle(selected_vehicle, Color(0.02, 0.42, 0.20))
	car.position = Vector3(0, 0.0, -5)
	car.name = "PlayerVehicle"
	add_child(car)

func _select_garage_vehicle(vehicle_type: String, paint: Color) -> void:
	selected_vehicle = vehicle_type
	if is_instance_valid(car):
		car.queue_free()
	car = _make_pakistani_vehicle(selected_vehicle, paint)
	car.position = Vector3(0, 0.0, -5)
	car.name = "PlayerVehicle"
	add_child(car)
	if is_instance_valid(garage_status):
		garage_status.text = "SELECTED: " + vehicle_type.to_upper()

func _start_driving(garage: Control) -> void:
	driving_started = true
	garage.visible = false
	speed = 0.0
	camera.position = Vector3(0, 5.2, car.position.z + 10.5)
	camera.look_at(Vector3(0, 1.0, car.position.z - 5.0), Vector3.UP)

func _toggle_pause() -> void:
	if game_over or not driving_started:
		return
	is_paused = not is_paused
	pause_panel.visible = is_paused
	if is_paused:
		speed = 0.0
		throttle = false
		braking = false

func _show_end_screen() -> void:
	end_panel.visible = true
	_save_progress()

func _restart_run() -> void:
	game_over = false
	is_paused = false
	driving_started = true
	lives = 3
	distance_km = 0.0
	mission_complete = false
	speed = 0.0
	crash_cooldown = 1.5
	car.position = Vector3(0, 0.0, -5)
	for i in range(traffic.size()):
		traffic[i].position = Vector3([-3.3, 0.0, 3.3][i % 3], 0.0, -float(i) * 42.0 - 55.0)
	for i in range(coin_pickups.size()):
		coin_pickups[i].position = Vector3([-3.3, 0.0, 3.3][i % 3], 1.15, -float(i) * 27.0 - 30.0)
	end_panel.visible = false
	pause_panel.visible = false
	camera.position = Vector3(0, 5.2, car.position.z + 10.5)
	camera.look_at(Vector3(0, 1.0, car.position.z - 5.0), Vector3.UP)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.position = Vector3(0, 5.2, 5.5)
	camera.fov = 72
	add_child(camera)
	camera.current = true
	camera.look_at(Vector3(0, 1, -10), Vector3.UP)

func _make_control(text_value: String, pos: Vector2, size: Vector2, action: String) -> void:
	var button := Button.new()
	button.text = text_value
	button.position = pos
	button.size = size
	button.add_theme_font_size_override("font_size", 24)
	button.modulate = Color(1, 1, 1, 0.88)
	button.button_down.connect(func(): _set_control(action, true))
	button.button_up.connect(func(): _set_control(action, false))
	$HUD.add_child(button)

func _set_control(action: String, value: bool) -> void:
	match action:
		"left": steer_left = value
		"right": steer_right = value
		"gas": throttle = value
		"brake": braking = value

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.name = "HUD"
	add_child(layer)
	hud_label = Label.new()
	hud_label.position = Vector2(18, 14)
	hud_label.add_theme_font_size_override("font_size", 20)
	hud_label.add_theme_color_override("font_color", Color.WHITE)
	layer.add_child(hud_label)
	_make_control("◀", Vector2(24, 390), Vector2(100, 100), "left")
	_make_control("▶", Vector2(136, 390), Vector2(100, 100), "right")
	_make_control("BRAKE", Vector2(650, 410), Vector2(120, 76), "brake")
	_make_control("GAS", Vector2(790, 380), Vector2(140, 106), "gas")
	var pause_button := Button.new()
	pause_button.text = "PAUSE"
	pause_button.position = Vector2(820, 12)
	pause_button.size = Vector2(115, 48)
	pause_button.pressed.connect(_toggle_pause)
	layer.add_child(pause_button)
	mission_label = Label.new()
	mission_label.position = Vector2(18, 43)
	mission_label.size = Vector2(900, 30)
	mission_label.add_theme_font_size_override("font_size", 17)
	mission_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.28))
	layer.add_child(mission_label)

	pause_panel = Control.new()
	pause_panel.position = Vector2(300, 150)
	pause_panel.size = Vector2(360, 230)
	pause_panel.visible = false
	layer.add_child(pause_panel)
	var pause_bg := ColorRect.new()
	pause_bg.size = pause_panel.size
	pause_bg.color = Color(0.02, 0.06, 0.05, 0.96)
	pause_panel.add_child(pause_bg)
	var pause_title := Label.new()
	pause_title.text = "GAME PAUSED"
	pause_title.position = Vector2(30, 25)
	pause_title.size = Vector2(300, 50)
	pause_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_title.add_theme_font_size_override("font_size", 28)
	pause_panel.add_child(pause_title)
	var resume_button := Button.new()
	resume_button.text = "RESUME"
	resume_button.position = Vector2(75, 105)
	resume_button.size = Vector2(210, 55)
	resume_button.pressed.connect(_toggle_pause)
	pause_panel.add_child(resume_button)
	end_panel = Control.new()
	end_panel.position = Vector2(270, 130)
	end_panel.size = Vector2(420, 270)
	end_panel.visible = false
	layer.add_child(end_panel)
	var end_bg := ColorRect.new()
	end_bg.size = end_panel.size
	end_bg.color = Color(0.02, 0.06, 0.05, 0.97)
	end_panel.add_child(end_bg)
	var end_title := Label.new()
	end_title.text = "RACE OVER"
	end_title.position = Vector2(25, 25)
	end_title.size = Vector2(370, 55)
	end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_title.add_theme_font_size_override("font_size", 30)
	end_title.add_theme_color_override("font_color", Color(1.0, 0.75, 0.25))
	end_panel.add_child(end_title)
	var restart_button := Button.new()
	restart_button.text = "PLAY AGAIN"
	restart_button.position = Vector2(95, 145)
	restart_button.size = Vector2(230, 60)
	restart_button.pressed.connect(_restart_run)
	end_panel.add_child(restart_button)

	# First-launch vehicle garage overlay.
	var garage := Control.new()
	garage.name = "VehicleGarage"
	garage.position = Vector2(170, 55)
	garage.size = Vector2(620, 430)
	layer.add_child(garage)

	var backdrop := ColorRect.new()
	backdrop.position = Vector2.ZERO
	backdrop.size = garage.size
	backdrop.color = Color(0.025, 0.07, 0.06, 0.96)
	garage.add_child(backdrop)

	var title := Label.new()
	title.text = "RANA RACING PAKISTAN"
	title.position = Vector2(24, 16)
	title.size = Vector2(570, 48)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.45, 0.95, 0.62))
	garage.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "GARAGE  |  APNI SAWARI SELECT KAREIN"
	subtitle.position = Vector2(20, 66)
	subtitle.size = Vector2(580, 34)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 17)
	subtitle.add_theme_color_override("font_color", Color.WHITE)
	garage.add_child(subtitle)

	garage_status = Label.new()
	garage_status.text = "SELECTED: MEHRAN"
	garage_status.position = Vector2(20, 108)
	garage_status.size = Vector2(580, 30)
	garage_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	garage_status.add_theme_font_size_override("font_size", 18)
	garage_status.add_theme_color_override("font_color", Color(0.95, 0.82, 0.32))
	garage.add_child(garage_status)

	var vehicle_names := ["MEHRAN", "RICKSHAW", "BUS", "TRUCK", "BIKE"]
	var vehicle_ids := ["mehran", "rickshaw", "bus", "truck", "bike"]
	var vehicle_colors := [Color(0.02, 0.42, 0.20), Color(0.05, 0.48, 0.2), Color(0.88, 0.72, 0.12), Color(0.12, 0.32, 0.68), Color(0.78, 0.12, 0.08)]
	for i in range(vehicle_names.size()):
		var choice := Button.new()
		choice.text = vehicle_names[i]
		choice.position = Vector2(35 + (i % 3) * 185, 160 + int(i / 3) * 66)
		choice.size = Vector2(165, 52)
		choice.add_theme_font_size_override("font_size", 18)
		choice.pressed.connect(_select_garage_vehicle.bind(vehicle_ids[i], vehicle_colors[i]))
		garage.add_child(choice)

	var drive_button := Button.new()
	drive_button.text = "START DRIVING"
	drive_button.position = Vector2(155, 315)
	drive_button.size = Vector2(310, 66)
	drive_button.add_theme_font_size_override("font_size", 24)
	drive_button.add_theme_color_override("font_color", Color(0.04, 0.18, 0.08))
	drive_button.pressed.connect(_start_driving.bind(garage))
	garage.add_child(drive_button)

	var hint := Label.new()
	hint.text = "Pakistan ka flag har sawari par"
	hint.position = Vector2(20, 388)
	hint.size = Vector2(580, 28)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color.WHITE)
	garage.add_child(hint)
