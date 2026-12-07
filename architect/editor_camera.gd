
extends Camera3D


# ==========================================
# PARAMETRES
# ==========================================

const ORBIT_SENSITIVITY: float = 0.005

const PAN_SENSITIVITY: float = 1.0

const ZOOM_FACTOR: float = 1.12

const MIN_ZOOM: float = 0.5

const MAX_ZOOM: float = 512.0

const MIN_PITCH: float = -89.0

const MAX_PITCH: float = 89.0

const DEFAULT_YAW: float = 45.0

const DEFAULT_PITCH: float = 35.0

const DEFAULT_ZOOM: float = 20.0


# ==========================================
# ETAT
# ==========================================

var target := Vector3.ZERO

var yaw: float = deg_to_rad(DEFAULT_YAW)

var pitch: float = deg_to_rad(DEFAULT_PITCH)

var orbiting: bool = false

var panning: bool = false


# ==========================================
# INITIALISATION
# ==========================================

func _ready() -> void:

	projection = Camera3D.PROJECTION_ORTHOGONAL

	size = DEFAULT_ZOOM

	near = 0.05

	far = 10000.0

	keep_aspect = Camera3D.KEEP_HEIGHT

	current = true

	update_transform()


# ==========================================
# POSITION DE LA CAMERA
# ==========================================

func update_transform() -> void:

	var direction := Vector3(
		sin(yaw) * cos(pitch),
		sin(pitch),
		cos(yaw) * cos(pitch)
	)

	var distance: float = maxf(
		40.0,
		size * 2.0
	)

	position = target + direction * distance

	look_at(target, Vector3.UP)


# ==========================================
# ORBITE
# ==========================================

func orbit(relative: Vector2) -> void:

	yaw -= relative.x * ORBIT_SENSITIVITY

	pitch += relative.y * ORBIT_SENSITIVITY

	yaw = fposmod(yaw, TAU)

	pitch = clampf(
		pitch,
		deg_to_rad(MIN_PITCH),
		deg_to_rad(MAX_PITCH)
	)

	update_transform()


# ==========================================
# PANORAMIQUE
# ==========================================

func pan(relative: Vector2) -> void:

	var viewport_height: float = maxf(
		get_viewport().get_visible_rect().size.y,
		1.0
	)

	var units_per_pixel: float = (
		size / viewport_height
	)

	var right: Vector3 = global_transform.basis.x

	var up: Vector3 = global_transform.basis.y

	target -= (
		right * relative.x
		* units_per_pixel
		* PAN_SENSITIVITY
	)

	target += (
		up * relative.y
		* units_per_pixel
		* PAN_SENSITIVITY
	)

	update_transform()


# ==========================================
# ZOOM
# ==========================================

func zoom(amount: float) -> void:

	size *= pow(ZOOM_FACTOR, amount)

	size = clampf(
		size,
		MIN_ZOOM,
		MAX_ZOOM
	)

	update_transform()


# ==========================================
# CADRAGE
# ==========================================

func focus_bounds(bounds: AABB) -> void:

	target = bounds.get_center()

	var diameter: float = bounds.size.length()

	size = clampf(
		diameter * 1.3,
		3.0,
		MAX_ZOOM
	)

	update_transform()


func reset_view() -> void:

	target = Vector3.ZERO

	yaw = deg_to_rad(DEFAULT_YAW)

	pitch = deg_to_rad(DEFAULT_PITCH)

	size = DEFAULT_ZOOM

	update_transform()


func stop_navigation() -> void:

	orbiting = false

	panning = false


func is_navigating() -> bool:

	return orbiting or panning


# ==========================================
# GESTION DES EVENEMENTS
# ==========================================

func handle_input(event: InputEvent) -> bool:

	# --------------------------------------
	# MOUVEMENT DE SOURIS
	# --------------------------------------

	if event is InputEventMouseMotion:

		if orbiting:

			orbit(event.relative)

			return true

		if panning:

			pan(event.relative)

			return true

		return false


	# --------------------------------------
	# TRACKPAD
	# --------------------------------------

	if event is InputEventMagnifyGesture:

		if event.factor > 0.0:

			size /= event.factor

			size = clampf(
				size,
				MIN_ZOOM,
				MAX_ZOOM
			)

			update_transform()

		return true


	if event is InputEventPanGesture:

		if event.shift_pressed:

			pan(event.delta * 15.0)

		else:

			zoom(event.delta.y * 0.4)

		return true


	# --------------------------------------
	# BOUTONS
	# --------------------------------------

	if event is InputEventMouseButton:

		# Navigation type Blender.

		if event.button_index == MOUSE_BUTTON_MIDDLE:

			if event.pressed:

				panning = event.shift_pressed

				orbiting = not panning

			else:

				stop_navigation()

			return true


		# Alternative Mac : Option + clic.

		if event.button_index == MOUSE_BUTTON_LEFT:

			if event.pressed and event.alt_pressed:

				panning = event.shift_pressed

				orbiting = not panning

				return true

			if not event.pressed and is_navigating():

				stop_navigation()

				return true


		# Zoom.

		if event.pressed:

			if event.button_index == MOUSE_BUTTON_WHEEL_UP:

				zoom(-1.0)

				return true

			if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:

				zoom(1.0)

				return true

	return false
