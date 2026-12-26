extends Control
@onready var texture_rect: TextureRect = $PanelContainer/VBoxContainer/TextureRect


var ads := [
	{ "texture": preload("res://orange.png"), "size": Vector2(240, 180) },
	{ "texture": preload("res://icon.svg"), "size": Vector2(300, 150) },
]
# Called when the node enters the scene tree for the first time.
var easy_close = false
func _ready() -> void:
	var ad = ads.pick_random()
	texture_rect.texture = ad["texture"]
	size = ad["size"] # or custom_minimum_size = ad["size"]


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

	
	


func _on_xbutton_pressed() -> void:
	queue_free()


func _on_panel_container_gui_input(event: InputEvent) -> void:
	if easy_close and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		queue_free()
