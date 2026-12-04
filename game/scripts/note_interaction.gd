@tool
class_name NoteInteraction
extends Interaction

## Páginas desta nota, na ordem em que o leitor as mostra.
@export var pages: Array[NotePage] = []
## Animação opcional (.gif ou SpriteFrames .tres) exibida no ícone do botão.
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
## Esconde esta nota até o GameState ter esta flag.
@export var required_flag: String = ""
## Gravada quando o jogador fecha o leitor depois de abrir esta nota.
@export var read_flag: String = ""
## Timeline aberta quando o jogador fecha esta nota pela primeira vez. Com [member read_flag] vazia, abre a cada vez.
@export_file("*.dtl") var read_timeline: String = ""

var _frames_player := SpriteFramesPlayer.new()


func _enter_tree() -> void:
	apply_resizable_icon()
	_configure_animation()


func _ready() -> void:
	apply_resizable_icon()
	_configure_animation()
	if Engine.is_editor_hint():
		return
	super()
	pressed.connect(_on_pressed)
	GameState.flag_changed.connect(_on_flag_changed)
	refresh_state()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_update_process_state()


func _process(delta: float) -> void:
	if _frames_player.advance(delta):
		icon = _frames_player.get_current_texture()
	if not _frames_player.has_playable_frames():
		set_process(false)


func _configure_animation() -> void:
	if animated_frames == null:
		_frames_player.configure(null)
		set_process(false)
		return
	var first_tex := _frames_player.configure(animated_frames, animation_name, animation_speed_scale)
	if first_tex != null:
		icon = first_tex
		apply_resizable_icon()
	_update_process_state()


func _update_process_state() -> void:
	set_process(is_visible_in_tree() and _frames_player.has_playable_frames())


func refresh_state() -> void:
	var locked := not required_flag.is_empty() and not GameState.has_flag(required_flag)
	visible = not locked
	disabled = locked or DialogueDirector.is_running
	_update_cursor()


## Páginas exibidas por [method open_note]. Sobrescreva para montar a nota em código.
func get_pages() -> Array[NotePage]:
	return pages


## Abre o leitor com [method get_pages]. Sobrescreva para mudar o que o clique faz.
func open_note() -> void:
	var viewer := _find_viewer()
	if viewer == null:
		push_error("NoteInteraction: note viewer not found")
		return
	viewer.open(get_pages())
	if read_flag.is_empty() and read_timeline.is_empty():
		return
	if not read_flag.is_empty() and GameState.has_flag(read_flag):
		return
	if not viewer.closed.is_connected(_on_read_closed):
		viewer.closed.connect(_on_read_closed, CONNECT_ONE_SHOT)


func _on_read_closed() -> void:
	if not read_flag.is_empty():
		GameState.set_flag(read_flag)
	if not read_timeline.is_empty():
		DialogueDirector.start(read_timeline)


func _on_flag_changed(_flag: String, _value: bool) -> void:
	refresh_state()


func _on_pressed() -> void:
	if not _can_read():
		return
	open_note()


func _can_read() -> bool:
	if DialogueDirector.is_running or _is_note_open():
		return false
	if not required_flag.is_empty() and not GameState.has_flag(required_flag):
		return false
	if get_pages().is_empty():
		push_warning("NoteInteraction: no pages on %s" % name)
		return false
	return true


func _is_note_open() -> bool:
	var viewer := _find_viewer()
	return viewer != null and viewer.visible


func _find_viewer() -> NoteViewer:
	var node := get_tree().get_first_node_in_group(&"note_viewer")
	return node as NoteViewer
