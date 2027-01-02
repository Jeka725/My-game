extends Label

## Индикатор автосохранения
## Показывает уведомление при сохранении

var save_timer: float = 0.0
var show_duration: float = 2.0
var is_showing: bool = false

func _ready() -> void:
	visible = false
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_theme_font_size_override("font_size", 18)
	add_theme_color_override("font_color", Color(0.5, 1.0, 0.5))
	
	# Слушать сигнал сохранения
	if has_node("/root/Main/SaveManager"):
		var save_mgr = get_node("/root/Main/SaveManager")
		if save_mgr.auto_save_timer:
			save_mgr.auto_save_timer.timeout.connect(_on_game_saved)

func show_save_notification() -> void:
	text = "💾 Сохранено"
	visible = true
	is_showing = true
	save_timer = show_duration
	
	# Анимация исчезновения
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 1.0, 0.1)
	tween.tween_interval(show_duration)
	tween.tween_property(self, "modulate:a", 0.0, 0.5)
	tween.tween_callback(func(): visible = false; is_showing = false)

func _on_game_saved() -> void:
	show_save_notification()

func _process(delta: float) -> void:
	if is_showing:
		save_timer -= delta
