class_name FittingScroll extends ScrollContainer
## As tall as what is in it, but never taller than a share of the window. Beyond that
## it scrolls, so a long text doesn't push everything below it off the screen.

@export_range(0.05, 1.0, 0.05) var most_of_window := 0.3


func _ready() -> void:
	horizontal_scroll_mode = SCROLL_MODE_DISABLED
	get_child(0).minimum_size_changed.connect(_fit)
	get_viewport().size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	custom_minimum_size.y = minf((get_child(0) as Control).get_combined_minimum_size().y,
			get_viewport_rect().size.y * most_of_window)
