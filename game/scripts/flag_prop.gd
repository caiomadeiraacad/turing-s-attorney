@tool
class_name FlagProp
extends AnimatedTextureRect

## Elemento visual de um local controlado por flags do GameState.
## Aceita tanto [member texture] estática quanto [member animated_frames] (.gif / SpriteFrames).
## Ignora cliques (mouse_filter = MOUSE_FILTER_IGNORE) para não bloquear hotspots.

## Se preenchida, só aparece quando o GameState tiver esta flag.
@export var show_flag: String = ""
## Se preenchida, desaparece quando o GameState tiver esta flag.
@export var hide_flag: String = ""


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	GameState.flag_changed.connect(_on_flag_changed)
	refresh_state()


func refresh_state() -> void:
	var shown := show_flag.is_empty() or GameState.has_flag(show_flag)
	var hidden := not hide_flag.is_empty() and GameState.has_flag(hide_flag)
	visible = shown and not hidden


func _on_flag_changed(_flag: String, _value: bool) -> void:
	refresh_state()
