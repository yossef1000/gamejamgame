extends Node2D

# Node references
@onready var paddle: ColorRect = $paddle
@onready var background: ColorRect = $background
@onready var ball: ColorRect = $ball
@onready var gold_pickup: ColorRect = $gold_pickup
@onready var shield: ColorRect = $shield

@onready var ship: Sprite2D = $paddle/Sprite2D
@onready var catch_bar: ColorRect = $paddle/CatchBar
# Signals emitted to main.gd
signal paddle_hit()
signal paddle_miss()
signal gold()

# Ball speed ramping settings
var ball_speed: float = 280.0
const MAX_SPEED: float = 520.0
var ball_vel := Vector2([180, -180].pick_random(), randf_range(-200, -220))
var shield_active: bool = false
var gold_pickups: Array[ColorRect] = []


func _ready() -> void:
	gold_pickups.append(gold_pickup)
	move_gold_pickup(gold_pickup)
	update_paddle_visuals()

func set_gold_count(count: int) -> void:
	while gold_pickups.size() < count:
		var extra: ColorRect = gold_pickup.duplicate()
		add_child(extra)
		gold_pickups.append(extra)
		move_gold_pickup(extra)


# Toggles the bottom shield collision state and visual
func set_shield_active(active: bool) -> void:
	shield_active = active
	shield.visible = active

# Resizes the paddle width from shop upgrades
func set_paddle_width(new_width: float) -> void:
	paddle.size.x = new_width
	update_paddle_visuals()

func _process(delta: float) -> void:
	# Move ball and bounce off left, right, and top walls of the background playfield
	ball.position += ball_vel * delta
	if ball.position.x <= background.position.x:
		ball.position.x = background.position.x
		ball_vel.x = abs(ball_vel.x)
	elif ball.position.x >= background.position.x + background.size.x - ball.size.x:
		ball.position.x = background.position.x + background.size.x - ball.size.x
		ball_vel.x = -abs(ball_vel.x)
	if ball.position.y <= background.position.y:
		ball.position.y = background.position.y
		ball_vel.y = abs(ball_vel.y)

	var ball_rect := Rect2(ball.position, ball.size)
	var paddle_rect := Rect2(paddle.position, paddle.size)

	# Collect gold pickup and relocate it
	for pickup in gold_pickups:
		if ball_rect.intersects(Rect2(pickup.position, pickup.size)):
			gold.emit()
			move_gold_pickup(pickup)

	# Bounce off paddle only when moving downward
	if ball_vel.y > 0 and ball_rect.intersects(paddle_rect):
		ball.position.y = paddle.position.y - ball.size.y

		# Calculate hit position: -1.0 = far left, 0.0 = center, 1.0 = far right
		var hit_offset: float = (ball_rect.get_center().x - paddle_rect.get_center().x) / (paddle.size.x / 2.0)
		hit_offset = clamp(hit_offset, -1.0, 1.0)

		# Ramp up speed per bounce (capped at MAX_SPEED) and angle the X velocity
		ball_speed = min(ball_speed + 18.0, MAX_SPEED)
		ball_vel = Vector2(hit_offset * 0.9, -1.0).normalized() * ball_speed

		paddle_hit.emit()

	# Bounce off top of shield if active
	if shield_active and ball_vel.y > 0 and ball_rect.intersects(Rect2(shield.position, shield.size)):
		ball.position.y = shield.position.y - ball.size.y
		ball_vel.y = -abs(ball_vel.y) # Bounce back up, keep ball_speed
		paddle_miss.emit()
	# Ball fell below bottom edge: reset ball, speed, and trigger miss penalty
	elif ball.position.y > background.position.y + background.size.y:
		ball.position = background.position + background.size / 2.0
		ball_vel = Vector2([180, -180].pick_random(), randf_range(-220, -200))
		ball_speed = 280.0
		paddle_miss.emit()

	# Keep paddle horizontal position synced to mouse within playfield bounds
	paddle.position.x = clamp(
		get_local_mouse_position().x - paddle.size.x / 2.0,
		background.position.x,
		background.position.x + background.size.x - paddle.size.x
	)


# Resizes the paddle width from shop upgrades


func update_paddle_visuals() -> void:
	
	ship.position.x = paddle.size.x / 2.0
	catch_bar.size.x = paddle.size.x
	catch_bar.position = Vector2(0, 0)

# Places the gold target randomly in the upper 60% of the playfield
func move_gold_pickup(target: ColorRect) -> void:
	var margin := 20.0
	target.position = Vector2(
		randf_range(background.position.x + margin, background.position.x + background.size.x - gold_pickup.size.x - margin),
		randf_range(background.position.y + margin, background.position.y + background.size.y * 0.6)
	)
