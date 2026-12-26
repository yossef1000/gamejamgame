extends Node2D

# UI & scene node references
@onready var label: Label = %label                                    # Status text (press result, DAY CLEAR!, GAME OVER)
@onready var label_2: Label = %label2                                 # Paddle feedback text (e.g., "-50!", "SHIELD!")
@onready var points_l: Label = %points                                # Total spendable cash display
@onready var retention_b_ar: ProgressBar = %RetentionBAr              # Viewer retention bar (0–100; hitting 0 = lose)
@onready var quotaL: Label = %quotaL                                  # Current day quota progress ("day_points / quota")
@onready var timer: Label = %timer                                    # Current day & countdown timer
@onready var presscontainer: SubViewportContainer = $presscontainer   # Hydraulic press minigame container
@onready var paddlecontainer: SubViewportContainer = $paddlecontainer # Paddle minigame container
@onready var shop: Control = $shoplayer/shop                                    # Shop UI shown after clearing a day
@onready var combo_bar: TextureProgressBar = %combo_bar               # Shared cross-game combo timer bar
@onready var combo_label: Label = %combo_label                        # Shows current gold streak ("x2", "x3", etc.)
@onready var retry: Button = %retry                                   # Retry button shown on Game Over
@onready var year: Label = %year
@onready var memo: Label = %memo

@onready var hydraulic_press: Node2D = $"presscontainer/pressviewport/hydraulic press"
@onready var paddle: Node2D = $paddlecontainer/paddleviewport/paddle
@onready var shop_buttons: Array[Button] = [
%slot1,
%slot2, 
%slot3
	]
	
@onready var popup = preload("uid://b1b3uvohkvapl")
@onready var popuplayer: CanvasLayer = $popuplayer



# Upgrade runtime state
var easy_close_unlocked: bool = false
var gold_bonus: int = 0
var shields_left: int = 0
var paddle_unlocked: bool = false
var current_offers: Array[String] = [] # Holds the upgrade ID sitting in each shop button
var endless_mode = false
# Data-driven shop upgrades: key = upgrade ID
var shop_dic = {
	"paddle": { "name": "Unlock Paddle", "cost": 250, "level": 0, "max_level": 1, "min_day": 1 },
	"gold_zone": { "name": "Gold Zone+", "cost": 200, "level": 0, "max_level": 3, "min_day": 1 },
	"combo_time": { "name": "Combo Time +1s", "cost": 350, "level": 0, "max_level": 3, "min_day": 2 },
	"combo_cap": { "name": "Combo Cap +0.5x", "cost": 600, "level": 0, "max_level": 3, "min_day": 5 },
	"slow_drain": { "name": "Slower Drain", "cost": 500, "level": 0, "max_level": 2, "min_day": 5 },
	"gold_value": { "name": "Gold Value +10", "cost": 350, "level": 0, "max_level": 3, "min_day": 2 },
	"paddle_shield": { "name": "Paddle Shield", "cost": 400, "level": 0, "max_level": 2, "min_day": 3 },
	"wider_paddle": { "name": "Wider Paddle", "cost": 300, "level": 0, "max_level": 3, "min_day": 2 },
	"extra_gold": { "name": "Extra Paddle Gold", "cost": 400, "level": 0, "max_level": 3, "min_day": 3 },
	"easy_close":{"name": "Easy popup close", "cost": 700, "level": 0 , "max_level": 1, "min_day": 5}
}
var boss_memos := {
	1998: "FROM: mgr@slopcorp.net\n[TIP] Press SPACE inside the yellow zone for a PERFECT hit and huge combo progress.",
	2000: "FROM: mgr@slopcorp.net\n[NOTICE] Ad-free trial expires next day (Day 3). Close pop-ups fast by clicking the X button.",
	2002: "FROM: mgr@slopcorp.net\n[TIP] Chain Gold hits across BOTH the crusher and paddle to keep your combo multiplier active.",
	2004: "FROM: mgr@slopcorp.net\n[TIP] Green hits give a small +0.5s combo grace extension. Use them to stay alive while waiting for Gold.",
	2006: "FROM: mgr@slopcorp.net\n[TIP] Combo multiplies your Quota progress only—your spendable shop cash always uses base values.",
	2008: "FROM: mgr@slopcorp.net\n[TIP] Missing the ball costs -50 cash, -20 retention, and resets your combo. Grab Paddle Shield when it appears.",
	2010: "FROM: mgr@slopcorp.net\n[TIP] Overwhelmed by pop-ups? Look for Easy Popup Close in the shop to close ads by clicking anywhere on them.",
	2012: "FROM: mgr@slopcorp.net\n[TIP] Wider Paddle expands your catch zone evenly from the center without stretching your ship.",
	2014: "FROM: mgr@slopcorp.net\n[TIP] Extra Paddle Gold spawns more targets at once, making it much easier to keep your streak alive.",
	2016: "FROM: mgr@slopcorp.net\n[TIP] Retention drain speeds up every day. Slower Drain permanently knocks it down to buy breathing room.",
	2018: "FROM: mgr@slopcorp.net\n[TIP] Slipping the hydraulic press flings the item away and breaks your combo. Don't rush the marker.",
	2020: "FROM: mgr@slopcorp.net\n[TIP] Gold Zone+ widens the yellow bar directly, making fast press speeds much easier to nail.",
	2022: "FROM: mgr@slopcorp.net\n[TIP] Combo Time +1s and Combo Cap +0.5x scale together—buy both to clear high quotas quickly.",
	2024: "FROM: mgr@slopcorp.net\n[TIP] Hitting the ball off the far left or right edge of the paddle gives sharper bounce angles to reach high gold orbs.",
	2026: "FROM: system@slopcorp.net\nTimeline parity reached. Clock out, or stay for endless overtime."
}
# Core game state
var day: int = 1
var points: int = 0          # Total cash kept across days for the shop
var day_points: int = 0      # Points earned ONLY during the current day (checked against quota)
var retention: float = 100.0
var time_left: float = 30.0
var round_active: bool = true

# Shared combo state (fed by gold hits from both minigames)
var combo: int = 0
var combo_time: float = 0.0

var pop_timer :float= 5

# Balance variables exposed in the Godot Inspector for easy tweaking
@export_group("Day & Quota")
@export var day_dur: float = 30.0        # Seconds per day
@export var quota: int = 300             # Starting quota for Day 1
@export var quota_mult: float = 1.28     # Quota multiplier each new day

@export_group("Retention")
@export var drain_rate: float = 6.0      # Starting passive retention drain per second
@export var drain_step: float = 2.0      # Extra drain added each day
@export var max_drain: float = 16.0      # Hard cap on drain rate

@export_group("Combo")
@export var max_combo_time: float = 4.0  # Seconds before combo expires after a gold hit
@export var combo_step: float = 0.2      # Multiplier bonus added per combo stack
@export var max_combo_mult: float = 2.5  # Hard cap on combo score multiplier
@export_group("popup")
@export var min_pop_time : float = 1
@export var max_pop_time: float = 4
@export var max_popups: int  = 20 

func _ready() -> void:
	retry.visible = false
	combo_bar.max_value = max_combo_time
	paddlecontainer.visible = paddle_unlocked
	shop.visible = false
	start_day()

# Builds a shuffled pool of eligible upgrades and assigns them to the shop buttons
func roll_shop() -> void:
	current_offers.clear()

	# 1. Build a pool of upgrades that are allowed today and NOT maxed out
	var pool: Array[String] = []
	for id in shop_dic:
		var item = shop_dic[id]
		if item["level"] < item["max_level"] and day >= item["min_day"]:
			pool.append(id)

	# 2. Shuffle the pool so the order is random
	pool.shuffle()

	# 3. Assign shuffled upgrades to each available shop button slot
	for i in range(shop_buttons.size()):
		if i < pool.size():
			var id: String = pool[i]
			current_offers.append(id)
			var item = shop_dic[id]
			shop_buttons[i].text = "%s ($%d)" % [item["name"], item["cost"]]
			shop_buttons[i].disabled = points < item["cost"]
			shop_buttons[i].visible = true
		else:
			shop_buttons[i].visible = false # Hide extra slot if we ran out of upgrades

# Pops the combo counter from the center with a springy settle
func pop_combo() -> void:
	combo_label.pivot_offset = combo_label.size / 2.0
	combo_label.scale = Vector2(1.8, 1.8)
	var tween = create_tween()
	tween.tween_property(combo_label, "scale", Vector2.ONE, 0.35)\
		.set_trans(Tween.TRANS_BACK)\
		.set_ease(Tween.EASE_OUT)

func pop_up_random() -> void:
	if popuplayer.get_child_count() >= max_popups:
		return
	var p = popup.instantiate()
	p.easy_close = easy_close_unlocked
	popuplayer.add_child(p)

	var vp := get_viewport_rect().size
	var margin := 16.0
	var pw: float = max(p.size.x, 300.0)
	var ph: float = max(p.size.y, 180.0)

	var min_x := 360.0 # clears your left sidebar width; adjust if needed
	var max_x: float = maxf(min_x, vp.x - pw - margin)
	var max_y: float = maxf(margin, vp.y - ph - 60.0) # clears the bottom RetentionBAr
	p.position = Vector2(
		randf_range(min_x, max_x),
		randf_range(margin, max_y)
	)
# Central helper for changing points, day quota progress, and retention
func add_score(pts: int, ret: float) -> void:
	var quota_pts: int = pts
	if pts > 0:
		var mult = min(max_combo_mult, 1.0 + (combo * combo_step))
		quota_pts = int(pts * mult)
	retention = clamp(retention + ret, 0.0, 100.0)
	points = max(0, points + pts)            # Base value only
	day_points = max(0, day_points + quota_pts) # Combo still carries quota

# Attempts to purchase an upgrade from shop_dic
func buy_upgrade(id: String) -> void:
	var item = shop_dic[id]
	if item["cost"] > points or item["level"] >= item["max_level"]:
		return
	points -= item["cost"]
	item["level"] += 1
	item["cost"] = int(item["cost"] * 2) # 200 -> 360 -> 648
	if id == "slow_drain":
		drain_rate = max(2.0, drain_rate - 1.5)
	apply_upgrade()
	update_hud()
func get_next_pop_delay() -> float:
	# Days 1-2 are ad-free, so scaling starts at Day 3 (popup_days = 0)
	var popup_days: int = max(0, day - 3)
	var scaled_min: float = max(min_pop_time, 3.0 - (popup_days * 0.25))
	var scaled_max: float = max(scaled_min + 0.5, max_pop_time - (popup_days * 0.35))
	return randf_range(scaled_min, scaled_max)
# Buys the upgrade currently assigned to the given shop button slot
func buy_slot(slot_idx: int) -> void:
	if slot_idx >= current_offers.size():
		return

	var id: String = current_offers[slot_idx]
	var item = shop_dic[id]

	# Safety check in case they can't afford it or it's already maxed
	if item["cost"] > points or item["level"] >= item["max_level"]:
		return

	buy_upgrade(id)
	shop_buttons[slot_idx].visible = false # Hide this slot after buying

	# Re-check if the player can still afford the other open button(s)
	for i in range(current_offers.size()):
		if shop_buttons[i].visible:
			var other_item = shop_dic[current_offers[i]]
			shop_buttons[i].disabled = points < other_item["cost"]

# Pushes owned shop upgrade levels to the active game scenes
func apply_upgrade() -> void:
	if shop_dic["paddle"]["level"] >= 1:
		paddlecontainer.visible = true
		paddle_unlocked = true

	var gold_lvl: int = shop_dic["gold_zone"]["level"]
	hydraulic_press.set_gold_half_width(0.05 + (gold_lvl * 0.025))

	max_combo_time = 4.0 + (shop_dic["combo_time"]["level"] * 1.0)
	combo_bar.max_value = max_combo_time
	max_combo_mult = 2.5 + (shop_dic["combo_cap"]["level"] * 0.5)
	gold_bonus = shop_dic["gold_value"]["level"] * 10
	paddle.set_paddle_width(80.0 + (shop_dic["wider_paddle"]["level"] * 20.0))
	paddle.set_gold_count(1 + shop_dic["extra_gold"]["level"])
	easy_close_unlocked = shop_dic["easy_close"]["level"] >= 1
# Scales difficulty for the next day and restarts the round
func advance_day() -> void:
	
	day += 1
	quota = int(quota * quota_mult)
	day_dur = min(60.0, 30.0 + (day - 1) * 5.0)
	drain_rate = min(max_drain, drain_rate + drain_step)
	shop.visible = false
	start_day()

# Resets per-day counters and enables the active minigames
func start_day() -> void:
	pop_timer = get_next_pop_delay()
	shields_left = shop_dic["paddle_shield"]["level"]
	combo = 0
	combo_time = 0.0
	day_points = 0
	retention = 100.0
	time_left = day_dur
	if day == 1 and memo.text == "": memo.text = boss_memos[1998]
	round_active = true
	presscontainer.process_mode = Node.PROCESS_MODE_INHERIT
	if paddle_unlocked:
		paddlecontainer.process_mode = Node.PROCESS_MODE_INHERIT
	else:
		paddlecontainer.process_mode = Node.PROCESS_MODE_DISABLED
	update_hud()

func _process(delta: float) -> void:
	if not round_active:
		return

	# Tick down the shared combo timer and reset combo if it runs out
	combo_time = max(0.0, combo_time - delta)
	if combo_time <= 0.0:
		combo = 0

	# Passive retention drain and day countdown
	retention = clamp(retention - drain_rate * delta, 0.0, 100.0)
	time_left = max(0.0, time_left - delta)
	if day >= 3:
		pop_timer = max(0.0, pop_timer - delta)
	if pop_timer <= 0.0:
		pop_up_random()
		pop_timer = get_next_pop_delay()
	
	update_hud()

	# Lose if retention hits 0; otherwise check quota when time runs out
	if retention <= 0.0:
		end_round(false)
	elif time_left <= 0.0:
		end_round(day_points >= quota)


# Freezes both minigames and shows either the shop or Game Over text
func end_round(won: bool) -> void:
	round_active = false
	presscontainer.process_mode = Node.PROCESS_MODE_DISABLED
	paddlecontainer.process_mode = Node.PROCESS_MODE_DISABLED
	for child in popuplayer.get_children():
		child.queue_free()
	if won:
		print("DAY %d CLEARED!" % day)
		var current_year: int = 1998 + (day - 1) * 2
		if current_year >= 2026 and not endless_mode:
			endless_mode = true
			label.text = "HISTORY SUCCESSFULLY ROT-IFIED"
			memo.text = boss_memos[2026]
		else:
			label.text = "DAY CLEAR!"
			memo.text = boss_memos.get(current_year, "FROM: system@slopcorp.net | SUBJ: Overtime\nQuota cleared. Keep scrolling.")
		shop.visible = true
		roll_shop()
	else:
		print("GAME OVER")
		label.text = "GAME OVER"
		retry.visible = true

# Syncs all HUD elements and paddle shield state with current variables
func update_hud() -> void:
	year.text = "TIMELINE: %d" % (1998 + (day - 1) * 2)
	paddle.set_shield_active(shields_left > 0)
	combo_bar.value = combo_time
	points_l.text = str(points)
	retention_b_ar.value = retention
	timer.text = "%.1fs" % time_left
	points_l.text = "CASH: $%d" % points
	quotaL.text = "QUOTA: %d / %d" % [day_points, quota]
	combo_label.text = "COMBO: x%d" % combo if combo > 0 else ""
	memo.get_parent().visible = memo.text != ""
	# --- Hydraulic Press Signals ---

func _on_hydraulic_press_press_finished() -> void:
	label.text = ""

func _on_hydraulic_press_press_started(result: String) -> void:
	if not round_active:
		return
	if result == "gold":
		add_score(40 + gold_bonus, 18)
		combo += 1
		combo_time = max_combo_time
		pop_combo()
	elif result == "green":
		add_score(10, 6)
		combo_time = min(max_combo_time, combo_time + 0.5) # Small grace extension on normal hits
	elif result == "slipped" or result == "timeout":
		add_score(-30, -15)
		combo = 0
		combo_time = 0.0

	print("points: ", points)
	if result != "gold":
		label.text = result

# --- Paddle Game Signals ---

func _on_paddle_paddle_hit() -> void:
	if not round_active:
		return
	add_score(10, 4)
	combo_time = min(max_combo_time, combo_time + 0.5) # Small grace extension on normal bounces
	print("hit")
	label_2.text = " "

func _on_paddle_paddle_miss() -> void:
	if not round_active:
		return
	if shields_left > 0:
		shields_left -= 1
		label_2.text = "SHIELD!"
		print("SHIELD SAVED!")
		return
	add_score(-50, -20)
	combo = 0
	combo_time = 0.0
	label_2.text = "-50!"
	print("MISS!")

func _on_paddle_gold() -> void:
	if not round_active:
		return
	print("gold")
	add_score(30 + gold_bonus, 12)
	combo += 1
	combo_time = max_combo_time
	pop_combo()

# --- Shop & Flow Buttons ---

func _on_button_pressed() -> void:
	buy_slot(0)

func _on_slot_2_pressed() -> void:
	buy_slot(1)

func _on_slot_3_pressed() -> void:
	buy_slot(2)

func _on_next_day_pressed() -> void:
	advance_day()

func _on_retry_pressed() -> void:
	get_tree().reload_current_scene()
