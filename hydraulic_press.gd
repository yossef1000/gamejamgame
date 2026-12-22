extends Node2D

# Signals emitted to main.gd
signal press_finished()
signal press_started(result: String)

var last_result: String = ""

# Node references
@onready var smashburst: CPUParticles2D = $smashburst # Burst particles on full crush
@onready var crushdust: CPUParticles2D = $crushdust   # Continuous dust while squishing
@onready var marker: ColorRect = $marker              # Moving timing cursor
@onready var piston: Node2D = $piston                 # Press head
@onready var object: Sprite2D = $target/object        # Current crushable item sprite
@onready var surface: Marker2D = $table/surface       # Top surface of the table
@onready var target: Node2D = $target                 # Container scaled during crushing
@onready var bottom: Marker2D = $piston/bottom        # Bottom edge of the piston
@onready var yellow: ColorRect = $yellow              # Gold target zone indicator

# Assign item sprites in the Inspector
@export var item_textures: Array[Texture2D] = []

# Juice: screen shake and brief impact freeze-frame (hitstop)
var shake_strength: float = 0.0
var base_pos: Vector2
var hitstop_timer: float = 0.0

# Piston & crush animation state
var obj_height: float = 0.0
var press_prog: float = 0.0 # Normalized 0.0 -> 1.0 progress of the drop
var press_dur: float = 2.0  # How long the current press takes
var start_y: float          # Resting piston Y position
var end_y: float            # Crushed piston Y position

# Timing bar movement
var bar_pos: float = 0.0 # Normalized 0.0 (left) -> 1.0 (right)
var direction: int = 1
var speed: float = 1.0

# State machine for each press cycle
enum state { AIMING, PRESSING, SLIPPED, RESSETING }
var current_state = state.AIMING

# Slip & reset variables
var reset_timer: float = 0.0
var target_start_pos: Vector2
var slip_dir: int = 1

# Timing bar gold zone settings
const BAR_WIDTH: float = 360.0
var gold_half_width: float = 0.05 # 0.05 = 0.45 to 0.55 (36px wide)

# Updates the gold zone width and centers it on the timing bar
func set_gold_half_width(new_half_width: float) -> void:
	gold_half_width = new_half_width
	var zone_width: float = (gold_half_width * 2.0) * BAR_WIDTH
	yellow.size.x = zone_width
	yellow.position.x = (BAR_WIDTH - zone_width) / 2.0

func _ready() -> void:
	set_gold_half_width(gold_half_width)
	base_pos = position
	spawn_random_object()
	start_y = piston.global_position.y
	# Calculate piston target Y so its bottom stops just above the table surface
	var bottom_offset: float = bottom.global_position.y - piston.global_position.y
	end_y = surface.global_position.y - 8 - bottom_offset
	target_start_pos = target.global_position

func _process(delta: float) -> void:
	# Decay screen shake back to base_pos
	if shake_strength > 0.0:
		position = base_pos + Vector2(
			randf_range(-shake_strength, shake_strength),
			randf_range(-shake_strength, shake_strength)
		)
		shake_strength = lerp(shake_strength, 0.0, 12.0 * delta)
		if shake_strength < 0.2:
			shake_strength = 0.0
			position = base_pos

	# Pause animation briefly on hitstop for punchier gold impacts
	if hitstop_timer > 0.0:
		hitstop_timer -= delta
		return

	if current_state == state.AIMING:
		# Bounce the timing marker back and forth along the 360px track
		bar_pos += delta * speed * direction
		marker.position.x = bar_pos * (360 - marker.size.x)
		if bar_pos >= 1.0:
			bar_pos = 1.0
			direction *= -1
		elif bar_pos <= 0.0:
			bar_pos = 0.0
			direction *= -1

	elif current_state == state.PRESSING:
		# Move piston down and squash the object proportionally while keeping volume visually wide
		press_prog += delta / press_dur
		piston.global_position.y = lerp(start_y, end_y, clamp(press_prog, 0.0, 1.0))
		var gap: float = surface.global_position.y - bottom.global_position.y
		if gap < obj_height:
			crushdust.emitting = true
			var new_height: float = max(8.0, gap)
			target.scale.y = new_height / obj_height
			target.scale.x = 1.0 + (1.0 - target.scale.y) * 0.6
		if press_prog >= 1.0:
			crushdust.emitting = false
			smashburst.restart()
			smashburst.emitting = true
			shake_strength = 10.0 if last_result == "gold" else 5.0
			if last_result == "gold":
				hitstop_timer = 0.08
			press_finished.emit()
			reset_timer = 0.6
			current_state = state.RESSETING

	elif current_state == state.SLIPPED:
		# Slam down fast and fling the item off the side of the table
		press_prog += delta / press_dur
		piston.global_position.y = lerp(start_y, end_y + 8, clamp(press_prog, 0.0, 1.0))
		var gap: float = surface.global_position.y - bottom.global_position.y
		if gap < obj_height:
			target.position.x += slip_dir * 900 * delta
			target.position.y -= 150 * delta
			target.rotation += 12 * slip_dir * delta
		if press_prog >= 1.0:
			shake_strength = 14.0
			press_finished.emit()
			reset_timer = 0.6
			current_state = state.RESSETING

	elif current_state == state.RESSETING:
		# Wait briefly, then restore everything and spawn the next object
		reset_timer -= delta
		if reset_timer <= 0.0:
			piston.global_position.y = start_y
			target.global_position = target_start_pos
			target.scale = Vector2.ONE
			target.rotation = 0.0
			bar_pos = 0.0
			direction = 1
			marker.position.x = 0.0
			current_state = state.AIMING
			spawn_random_object()

func _input(event: InputEvent) -> void:
	if current_state == state.AIMING:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
			current_state = state.PRESSING
			press_prog = 0.0

			# Check which zone the marker landed in
			if bar_pos <= 0.5 + gold_half_width and bar_pos >= 0.5 - gold_half_width:
				print("gold")
				press_dur = randf_range(0.45, 0.55)
				last_result = "gold"
			elif bar_pos >= 0.30 and bar_pos <= 0.70:
				press_dur = randf_range(1.0, 1.5)
				last_result = "green"
				print("pressing")
			else:
				current_state = state.SLIPPED
				press_dur = 0.35
				slip_dir = -1 if bar_pos < 0.5 else 1
				print("slipped")
				last_result = "slipped"

			press_started.emit(last_result)

# Picks a random sprite, aligns its bottom edge to the table, and randomizes bar speed
func spawn_random_object() -> void:
	if item_textures.is_empty():
		return

	var picked: Texture2D = item_textures.pick_random()
	object.texture = picked
	obj_height = picked.get_height() * object.scale.y
	# Shift sprite upward so its bottom edge rests right on the table
	object.offset = Vector2(0.0, -picked.get_height() / 2.0)
	speed = randf_range(0.85, 1.45)
