class_name Interaction
extends Button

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


func _ready() -> void:
	# Sem foco de teclado: Enter e Espaço avançam as falas do Dialogic e,
	# com foco, apertariam de novo o último ponto clicado quando a fala acaba.
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	mouse_entered.connect(_set_hovered.bind(true))
	mouse_exited.connect(_set_hovered.bind(false))


## O ícone do Button, com expand_icon, encolhe junto com o controle.
## Sem isso, o tamanho mínimo fica preso ao tamanho da textura.
func apply_resizable_icon() -> void:
	expand_icon = true
	icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	for color_name in [
		&"icon_normal_color",
		&"icon_hover_color",
		&"icon_pressed_color",
		&"icon_hover_pressed_color",
		&"icon_disabled_color",
		&"icon_focus_color",
	]:
		add_theme_color_override(color_name, Color.WHITE)
	if icon != null:
		flat = true


func _set_hovered(value: bool) -> void:
	_hovered = value
	_update_cursor()


func _update_cursor() -> void:
	InteractionCursor.apply(self, kind, cursor_scale, _hovered and not disabled)
