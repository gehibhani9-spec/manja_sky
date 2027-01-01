extends RefCounted

## Dynamic wind field with thermals, shear layers, gusts, and map-specific behavior

class_name WindField

# Base wind
@export var base_speed: float = 6.0
@export var base_direction: Vector3 = Vector3(1, 0, 0)
@export var turbulence: float = 0.5

# Thermals (updrafts)
@export var thermal_strength: float = 4.0
@export var thermal_frequency: float = 0.1
@export var thermal_radius: float = 30.0
@export var thermal_height: float = 200.0

# Wind shear (altitude layers)
@export var shear_layers: int = 2
@export var shear_layer_height: float = 100.0

# Gusts
@export var gust_chance: float = 0.1
@export var gust_strength: float = 3.0
@export var gust_duration: float = 2.0

# Special map mechanics
var special_type: String = ""
var special_params: Dictionary = {}

# Deterministic noise
var noise_seed: int = 0
var time_accumulator: float = 0.0

# Active thermals
var thermals: Array[Dictionary] = []

# Active gusts
var gusts: Array[Dictionary] = []

func init(map_data: Dictionary, seed: int) -> void:
	base_speed = map_data.wind.base_speed
	base_direction = Vector3(map_data.wind.base_dir[0], map_data.wind.base_dir[1], map_data.wind.base_dir[2]).normalized()
	turbulence = map_data.wind.turbulence
	thermal_strength = map_data.wind.thermal_strength
	thermal_frequency = map_data.wind.thermal_freq
	shear_layers = map_data.wind.shear_layers
	gust_chance = map_data.wind.gust_chance
	gust_strength = map_data.wind.gust_strength

	special_type = map_data.special
	special_params = {}

	noise_seed = seed
	randomize()
	# Use seed for deterministic noise
	# In practice, use FastNoiseLite with seed

	_generate_thermals(map_data.bounds)
	_generate_shear_layers()

func _generate_thermals(bounds: Dictionary) -> void:
	thermals.clear()
	var count = int(bounds.radius * 2 * thermal_frequency)
	for i in range(count):
		var angle = randf() * TAU
		var dist = randf() * bounds.radius * 0.8
		var x = cos(angle) * dist
		var z = sin(angle) * dist
		var strength = thermal_strength * randf_range(0.5, 1.5)
		var radius = thermal_radius * randf_range(0.7, 1.3)
		thermals.append({
			"position": Vector3(x, 0, z),
			"strength": strength,
			"radius": radius,
			"height": thermal_height,
			"phase": randf() * TAU,
			"frequency": randf_range(0.05, 0.15)
		})

func _generate_shear_layers() -> void:
	# Shear layers handled in get_wind_at

func update(delta: float) -> void:
	time_accumulator += delta

	# Update thermal pulsing
	for thermal in thermals:
		thermal.phase += thermal.frequency * delta

	# Update gusts
	for gust in gusts:
		gust.timer -= delta
	gusts = [g for g in gusts if g.timer > 0]

	# Spawn new gusts
	if randf() < gust_chance * delta:
		_spawn_gust()

func _spawn_gust() -> void:
	var dir = base_direction.rotated(Vector3.UP, randf_range(-PI/4, PI/4))
	gusts.append({
		"direction": dir,
		"strength": gust_strength * randf_range(0.7, 1.3),
		"timer": gust_duration * randf_range(0.5, 1.5),
		"position": Vector3(randf_range(-500, 500), randf_range(10, 200), randf_range(-500, 500)),
		"radius": randf_range(20, 50)
	})

func get_wind_at(position: Vector3) -> Vector3:
	var wind = base_direction * base_speed

	# Altitude shear
	var altitude = position.y
	if shear_layers > 0:
		var layer = int(altitude / shear_layer_height)
		layer = clamp(layer, 0, shear_layers - 1)
		var shear_angle = (layer * 0.3) * sin(time_accumulator * 0.1)  # Slowly rotating shear
		var shear_dir = base_direction.rotated(Vector3.UP, shear_angle)
		wind = wind.lerp(shear_dir * base_speed, 0.5)

	# Thermals
	for thermal in thermals:
		var to_thermal = thermal.position - Vector3(position.x, 0, position.z)
		var dist = to_thermal.length()
		if dist < thermal.radius and position.y < thermal.height:
			var influence = 1.0 - (dist / thermal.radius)
			influence *= 0.5 + 0.5 * sin(thermal.phase)
			wind.y += thermal.strength * influence

	# Gusts
	for gust in gusts:
		var to_gust = gust.position - position
		var dist = to_gust.length()
		if dist < gust.radius:
			var influence = 1.0 - (dist / gust.radius)
			wind += gust.direction * gust.strength * influence

	# Turbulence (Perlin noise approximation)
	var turb = _turbulence_noise(position, time_accumulator) * turbulence
	wind += turb

	# Special map mechanics
	wind = _apply_special_mechanics(wind, position)

	return wind

func _apply_special_mechanics(wind: Vector3, position: Vector3) -> Vector3:
	match special_type:
		"thermal_streets":  # Chandni Chowk - narrow street thermals
			# Strong vertical channels between buildings
			var street_wind = _street_thermal(position)
			wind += street_wind

		"river_breeze":  # Sabarmati - consistent river updraft
			if position.y < 100:
				wind.y += 2.0 * (1.0 - position.y / 100.0)

		"sea_spray":  # Marine Drive - humidity affects line, not wind directly
			# Handled in line simulation
			pass

		"roof_hopping":  # Rajkot - discrete roof thermals
			var roof_wind = _roof_thermals(position)
			wind += roof_wind

		"valley_shifts":  # Dal Lake - sudden direction changes
			var shift = _valley_shift(position)
			wind = wind.lerp(shift, 0.3)

		"endless_sky":  # Rann - pure, clean wind
			# No modifications, already clean
			pass

		"tree_gaps":  # Lodhi - wind tunnels through trees
			var tunnel = _tree_tunnels(position)
			wind += tunnel

		"sanctuary_zones":  # Paro - calm zones near prayer flags
			var calm = _sanctuary_calm(position)
			wind *= calm

	return wind

func _street_thermal(position: Vector3) -> Vector3:
	# Simulate building-channeled wind
	# Grid of streets at 45 degrees
	var x = position.x
	var z = position.z
	var street_wind = Vector3.ZERO

	# Primary streets
	var street1 = sin(x * 0.05) * cos(z * 0.05)
	var street2 = cos(x * 0.05) * sin(z * 0.05)

	if abs(street1) > 0.7:
		street_wind.y += 5.0 * sign(street1)
	if abs(street2) > 0.7:
		street_wind.y += 3.0 * sign(street2)

	return street_wind

func _roof_thermals(position: Vector3) -> Vector3:
	# Discrete thermal pads on rooftops
	var grid_size = 40.0
	var gx = floor(position.x / grid_size)
	var gz = floor(position.z / grid_size)
	var hash = hash_seed(gx, gz, noise_seed)

	if hash < 0.3 and position.y < 150:  # 30% of roofs have thermals
		var strength = lerp(3.0, 10.0, hash * 3.0)
		return Vector3(0, strength * (1.0 - position.y / 150.0), 0)

	return Vector3.ZERO

func _valley_shift(position: Vector3) -> Vector3:
	# Sudden 90-degree wind shifts every 30-60 seconds
	var cycle = fmod(time_accumulator, 45.0)
	if cycle < 5.0:  # Transition period
		var t = cycle / 5.0
		var new_dir = base_direction.rotated(Vector3.UP, PI/2 * sin(time_accumulator * 0.1))
		return new_dir * base_speed
	return wind

func _tree_tunnels(position: Vector3) -> Vector3:
	# Wind accelerated through gaps between trees
	var tunnel_wind = Vector3.ZERO
	# Simplified: random narrow tunnels
	var noise = _turbulence_noise(position * 0.1, time_accumulator * 0.5)
	if noise.length() > 1.5:
		tunnel_wind = noise.normalized() * 4.0
	return tunnel_wind

func _sanctuary_calm(position: Vector3) -> float:
	# Prayer flag zones = calm areas
	# Paro: near monastery and prayer flag lines
	var calm_zones = [
		Vector3(0, 50, -200),   # Monastery
		Vector3(100, 30, 0),    # Prayer flags line 1
		Vector3(-100, 30, 50),  # Prayer flags line 2
	]

	for zone in calm_zones:
		var dist = (position - zone).length()
		if dist < 30:
			return lerp(1.0, 0.1, 1.0 - dist / 30.0)

	return 1.0

func _turbulence_noise(pos: Vector3, time: float) -> Vector3:
	# Simple pseudo-random turbulence (replace with FastNoiseLite in production)
	var x = sin(pos.x * 0.01 + time * 0.7) * cos(pos.z * 0.01 + time * 0.3)
	var y = sin(pos.y * 0.02 + time * 0.5) * cos(pos.x * 0.02 + time * 0.9)
	var z = sin(pos.z * 0.01 + time * 0.4) * cos(pos.y * 0.01 + time * 0.6)
	return Vector3(x, y * 0.5, z) * 2.0

func hash_seed(x: int, z: int, seed: int) -> float:
	var h = (x * 73856093) ^ (z * 19349663) ^ (seed * 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	h = (h ^ (h >> 16)) * 2685821657
	h = h ^ (h >> 15)
	return abs(h) / 4294967296.0

func get_wind_debug_info(position: Vector3) -> Dictionary:
	var wind = get_wind_at(position)
	return {
		"velocity": wind,
		"speed": wind.length(),
		"direction": wind.normalized() if wind.length() > 0 else Vector3.ZERO,
		"altitude": position.y,
		"in_thermal": _check_thermal(position),
		"in_gust": _check_gust(position)
	}

func _check_thermal(position: Vector3) -> bool:
	for thermal in thermals:
		var dist = (thermal.position - Vector3(position.x, 0, position.z)).length()
		if dist < thermal.radius and position.y < thermal.height:
			return true
	return false

func _check_gust(position: Vector3) -> bool:
	for gust in gusts:
		if (gust.position - position).length() < gust.radius:
			return true
	return false