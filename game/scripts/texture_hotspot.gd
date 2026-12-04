@tool
class_name TextureHotspot
extends AnimatedTextureRect

## Timeline reproduzida quando [member flag] não está definida.
@export_file("*.dtl") var timeline: String = ""
## Timeline reproduzida quando [member flag] já está definida. Deixe vazio para usar sempre [member timeline].
@export_file("*.dtl") var timeline_if_flag: String = ""
## Flag do GameState que troca para [member timeline_if_flag].
@export var flag: String = ""
## Esconde este ponto de interação até o GameState ter esta flag.
@export var required_flag: String = ""
## Desativa depois da primeira conversa bem-sucedida.
@export var one_shot: bool = false
## Normal mostra a mão aberta. Investigação mostra a lupa, que nasce na escala 0.8.
@export var kind: InteractionCursor.Kind = InteractionCursor.Kind.NORMAL:
	set(value):
		kind = value
		# O valor inicial 1 é o da mão. Ao escolher a lupa, ela passa para a escala padrão.
		if kind == InteractionCursor.Kind.INVESTIGACAO and is_equal_approx(cursor_scale, 1.0):
			cursor_scale = InteractionCursor.INVESTIGATE_SCALE
## Multiplica o tamanho base do cursor deste tipo. 1 mantém o tamanho base.
@export_range(0.5, 2.0, 0.05, "or_less", "or_greater") var cursor_scale: float = 1.0

var _hovered := false
var _used := false
var _active := true
var _pressed_inside := false


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	mouse_entered.connect(_set_hovered.bind(true))
	mouse_exited.connect(_set_hovered.bind(false))
	GameState.flag_changed.connect(_on_flag_changed)
	refresh_state()


func _gui_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	if not (event is InputEventMouseButton):
		return
	var mouse := event as InputEventMouseButton
	if mouse.button_index != MOUSE_BUTTON_LEFT:
		return
	if mouse.pressed:
		_pressed_inside = _active
		accept_event()
		return
	var fire := _pressed_inside and _active and _hovered
	_pressed_inside = false
	accept_event()
	if fire:
		_on_pressed()


func refresh_state() -> void:
	var hidden := not required_flag.is_empty() and not GameState.has_flag(required_flag)
	# Some durante a fala e volta quando DialogueDirector emite dialogue_finished.
	visible = not hidden and not DialogueDirector.is_running
	_active = visible and not (_used and one_shot) and not Location.is_input_locked(get_tree())
	if not visible:
		_hovered = false
	if not _active:
		_pressed_inside = false
	_update_cursor()


func _on_flag_changed(_flag: String, _value: bool) -> void:
	refresh_state()


func _on_pressed() -> void:
	if not _active or DialogueDirector.is_running:
		return
	var next := timeline
	if not timeline_if_flag.is_empty() and not flag.is_empty() and GameState.has_flag(flag):
		next = timeline_if_flag
	if not DialogueDirector.start(next):
		return
	if one_shot:
		_used = true
		refresh_state()


func _set_hovered(value: bool) -> void:
	_hovered = value
	if not value:
		_pressed_inside = false
	_update_cursor()


func _update_cursor() -> void:
	InteractionCursor.apply(self, kind, cursor_scale, _hovered and _active)
