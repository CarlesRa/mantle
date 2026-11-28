## Shared exit transition for UI screens.
## Lowers the music and fades the screen to black before the scene changes.
class_name UITransition
extends RefCounted

const DEFAULT_DURATION: float = 1.0
const FADE_LAYER_NAME: String = "UITransitionFade"
const FADE_LAYER_INDEX: int = 90


## Await this before changing scene so the music is down and the screen is black.
static func leave(ui: Control, duration: float = DEFAULT_DURATION) -> void:
	if ui == null:
		return
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	AudioManager.stop_music(duration)
	var fade_rect: ColorRect = _add_fade_layer(ui)
	var tween: Tween = ui.create_tween()
	tween.set_ignore_time_scale(true)
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(fade_rect, "color:a", 1.0, duration)
	await tween.finished


## Brings the UI back if the scene change fails and the screen stays put.
static func restore(ui: Control, duration: float = DEFAULT_DURATION) -> void:
	if ui == null:
		return
	var layer: Node = ui.get_node_or_null(FADE_LAYER_NAME)
	if layer is CanvasLayer:
		var fade_rect: ColorRect = layer.get_node_or_null("FadeRect") as ColorRect
		if fade_rect != null:
			var tween: Tween = ui.create_tween()
			tween.set_ignore_time_scale(true)
			tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			tween.tween_property(fade_rect, "color:a", 0.0, duration)
			await tween.finished
		layer.queue_free()
	ui.mouse_filter = Control.MOUSE_FILTER_STOP


static func _add_fade_layer(ui: Control) -> ColorRect:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = FADE_LAYER_NAME
	layer.layer = FADE_LAYER_INDEX
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	ui.add_child(layer)
	var fade_rect: ColorRect = ColorRect.new()
	fade_rect.name = "FadeRect"
	fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(fade_rect)
	return fade_rect
