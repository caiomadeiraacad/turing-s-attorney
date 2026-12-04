@tool
class_name AnimatedTextureRect
extends TextureRect

## [TextureRect] que também reproduz [SpriteFrames] (como arquivos .gif importados).
## Quando [member animated_frames] está vazio, comporta-se exatamente como um [TextureRect] estático.

## Animação opcional (.gif ou SpriteFrames .tres). Quando definida, substitui [member texture] quadro a quadro.
@export var animated_frames: SpriteFrames = null:
	set(value):
		animated_frames = value
		_configure_animation()
## Nome da animação dentro de [member animated_frames]. Em GIFs importados é "default".
@export var animation_name: StringName = &"default":
	set(value):
		animation_name = value
		_configure_animation()
## Multiplicador de velocidade da animação.
@export_range(0.1, 10.0, 0.05, "or_greater") var animation_speed_scale: float = 1.0:
	set(value):
		animation_speed_scale = value
		_configure_animation()
## Inicia a animação automaticamente quando visível.
@export var autoplay: bool = true:
	set(value):
		autoplay = value
		_update_process_state()

var _frames_player := SpriteFramesPlayer.new()
var _playing := true


func _ready() -> void:
	_playing = autoplay
	_configure_animation()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_update_process_state()


func _process(delta: float) -> void:
	if _frames_player.advance(delta):
		texture = _frames_player.get_current_texture()
	if not _frames_player.has_playable_frames():
		set_process(false)


## Aceita tanto [Texture2D] quanto [SpriteFrames] (ou null para limpar).
func set_visual(resource: Resource) -> void:
	if resource is SpriteFrames:
		_playing = autoplay
		animated_frames = resource as SpriteFrames
	elif resource is Texture2D:
		animated_frames = null
		texture = resource as Texture2D
	else:
		animated_frames = null
		texture = null


func play_animation() -> void:
	_playing = true
	_frames_player.reset()
	if _frames_player.is_valid():
		texture = _frames_player.get_current_texture()
	_update_process_state()


func stop_animation() -> void:
	_playing = false
	_update_process_state()


func _configure_animation() -> void:
	if animated_frames == null:
		_frames_player.configure(null)
		set_process(false)
		return
	var first_tex := _frames_player.configure(animated_frames, animation_name, animation_speed_scale)
	if first_tex != null:
		texture = first_tex
	_playing = autoplay
	_update_process_state()


func _update_process_state() -> void:
	var should_run := _playing and is_visible_in_tree() and _frames_player.has_playable_frames()
	set_process(should_run)
