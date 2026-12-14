class_name LoadingScreen
extends CanvasLayer

@onready var progress_bar: ProgressBar = $Background/Center/Panel/VBox/ProgressBar
@onready var status_label: Label = $Background/Center/Panel/VBox/StatusLabel


func set_progress(value: float) -> void:
	if progress_bar != null:
		progress_bar.value = clampf(value * 100.0, 0.0, 100.0)
	if status_label != null:
		status_label.text = "Loading... %d%%" % int(progress_bar.value)
