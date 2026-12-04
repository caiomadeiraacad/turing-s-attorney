extends Control

## Abertura do jogo: quadros com legenda, um por vez, com fade e zoom lento.
## O jogo abre aqui uma vez. "Reiniciar o jogo" vai direto ao escritório e pula esta cena.
## Clique, Enter ou Espaço avançam o quadro. Esc ou o botão "Pular abertura" vão direto para a próxima cena.

const GRAYSCALE_SHADER := preload("res://game/shaders/grayscale.gdshader")
const CARD_FONT_SIZE := 38
const TITLE_FONT_SIZE := 88

## Quadros na ordem em que aparecem.
@export var slides: Array[IntroSlide] = []
## Cena aberta quando a abertura termina ou é pulada.
@export_file("*.tscn") var next_scene: String = ""
## Duração de cada fade, de entrada e de saída, em segundos.
@export var fade_time: float = 0.8
## Escala final do zoom lento sobre a imagem ou o vídeo.
@export var zoom: float = 1.08

@onready var _image: AnimatedTextureRect = %Image
@onready var _video: VideoStreamPlayer = %Video
@onready var _caption_band: Control = %CaptionBand
@onready var _caption: Label = %Caption
@onready var _center_text: Label = %CenterText
@onready var _fade: ColorRect = %Fade
@onready var _skip_button: Button = %SkipButton

var _index := -1
var _leaving := false
var _finished := false
var _sequence: Tween
var _zoom_tween: Tween
var _grayscale: ShaderMaterial


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	_grayscale = ShaderMaterial.new()
	_grayscale.shader = GRAYSCALE_SHADER
	# O vídeo das frutas tem trilha de áudio. A abertura toca sem som.
	_video.volume = 0.0
	_video.finished.connect(_on_video_finished)
	_skip_button.focus_mode = Control.FOCUS_NONE
	_skip_button.mouse_default_cursor_shape = Control.CURSOR_ARROW
	_skip_button.pressed.connect(_finish)
	_fade.color.a = 1.0
	_play.call_deferred(0)


func _gui_input(event: InputEvent) -> void:
	var mouse := event as InputEventMouseButton
	if mouse != null and mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		_leave()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_finish()
	elif event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_leave()


func _play(index: int) -> void:
	if _finished:
		return
	if index >= slides.size():
		_finish()
		return
	_index = index
	_leaving = false
	var slide := slides[index]
	_kill_tweens()
	var media := _show(slide)
	_sequence = create_tween()
	_sequence.tween_property(_fade, "color:a", 0.0, fade_time)
	_sequence.tween_interval(maxf(slide.duration, 0.0))
	_sequence.tween_callback(_leave)
	# O GIF já se mexe sozinho e ocupa a altura toda da tela: com zoom, as bordas do desenho seriam cortadas.
	var is_gif := media == _image and slide.image is SpriteFrames
	if media != null:
		media.pivot_offset = media.size * 0.5
		media.scale = Vector2.ONE
	if media != null and not is_gif:
		_zoom_tween = create_tween()
		_zoom_tween.tween_property(media, "scale", Vector2.ONE * zoom, slide.duration + fade_time * 2.0)


## Mostra o quadro e devolve o nó da imagem ou do vídeo, ou null numa cartela preta.
func _show(slide: IntroSlide) -> Control:
	var has_video := slide.video != null
	var has_image := slide.image != null and not has_video
	_video.stop()
	_video.visible = has_video
	_image.visible = has_image
	var media: Control = null
	if has_video:
		_video.stream = slide.video
		_video.material = _grayscale if slide.grayscale else null
		_video.play()
		media = _video
	elif has_image:
		_image.set_visual(slide.image)
		# Foto cobre a tela e perde as bordas. GIF do WigglyPaint aparece inteiro, com faixas pretas dos lados.
		if slide.image is SpriteFrames:
			_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		else:
			_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_image.material = _grayscale if slide.grayscale else null
		media = _image
	_caption.text = slide.text
	_caption_band.visible = media != null and not slide.text.is_empty()
	_center_text.text = slide.text
	_center_text.visible = media == null
	_center_text.add_theme_font_size_override("font_size", TITLE_FONT_SIZE if slide.is_title else CARD_FONT_SIZE)
	return media


## Fecha o quadro atual com um fade e passa para o próximo.
func _leave() -> void:
	if _leaving or _finished or _index < 0:
		return
	_leaving = true
	if _sequence != null:
		_sequence.kill()
	_sequence = create_tween()
	_sequence.tween_property(_fade, "color:a", 1.0, fade_time)
	_sequence.tween_callback(_play.bind(_index + 1))


func _finish() -> void:
	if _finished:
		return
	_finished = true
	_kill_tweens()
	_skip_button.disabled = true
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", 1.0, minf(fade_time, 0.4))
	tween.tween_callback(_video.stop)
	tween.tween_callback(SceneRouter.go_to.bind(next_scene))


func _on_video_finished() -> void:
	if _video.visible:
		_leave()


func _kill_tweens() -> void:
	if _sequence != null:
		_sequence.kill()
	if _zoom_tween != null:
		_zoom_tween.kill()
