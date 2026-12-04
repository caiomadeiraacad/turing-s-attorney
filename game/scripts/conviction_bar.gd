class_name ConvictionBar
extends Control

## Barra de convicção do juiz durante o julgamento, de HUMANO (esquerda) a IA (direita).
## O meio é o 0. Cada segmento vale um ponto de GameState.conviction.

## A barra só aparece quando o GameState tem esta flag.
@export var show_flag: String = "em_julgamento"
## Largura e altura de cada segmento, em pixels.
@export var segment_size: Vector2 = Vector2(24, 22)
## Espaço entre dois segmentos, em pixels.
@export var spacing: float = 4.0
## Tamanho da fonte de "HUMANO" e "IA".
@export var label_font_size: int = 16

const HUMAN_COLOR := Color(1.0, 0.55, 0.45)
const AI_COLOR := Color(0.45, 0.85, 1.0)
const EMPTY_COLOR := Color(0.15, 0.15, 0.15, 0.55)
const OUTLINE_COLOR := Color(0.12, 0.08, 0.03)
const CENTER_COLOR := Color(1.0, 0.93, 0.72)
const LABEL_COLOR := Color(1.0, 0.97, 0.9)
const GAIN_FLASH := Color(0.5, 1.0, 0.5)
const LOSS_FLASH := Color(1.0, 0.3, 0.3)
const LABEL_GAP := 10.0
const CENTER_GAP := 8.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	GameState.conviction_changed.connect(_on_conviction_changed)
	GameState.flag_changed.connect(_on_flag_changed)
	visible = GameState.has_flag(show_flag)


func _on_flag_changed(flag: String, value: bool) -> void:
	if flag == show_flag:
		visible = value


func _on_conviction_changed(_value: int, delta: int) -> void:
	if delta != 0:
		modulate = GAIN_FLASH if delta > 0 else LOSS_FLASH
		create_tween().tween_property(self, "modulate", Color.WHITE, 0.6)
	queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	var human_width := font.get_string_size("HUMANO", HORIZONTAL_ALIGNMENT_LEFT, -1, label_font_size).x
	var baseline := segment_size.y * 0.5 + font.get_ascent(label_font_size) * 0.5 - 2.0
	_draw_label(font, "HUMANO", Vector2(0, baseline))
	var side_count := GameState.CONVICTION_MAX
	var side_width := side_count * segment_size.x + (side_count - 1) * spacing
	var left_start := human_width + LABEL_GAP
	var center_x := left_start + side_width + CENTER_GAP * 0.5
	var value := GameState.conviction
	for i in side_count:
		# i = 0 é o segmento colado ao meio; os dois lados crescem para fora.
		var left_x := center_x - CENTER_GAP * 0.5 - (i + 1) * segment_size.x - i * spacing
		var right_x := center_x + CENTER_GAP * 0.5 + i * (segment_size.x + spacing)
		_draw_segment(left_x, HUMAN_COLOR if value <= -(i + 1) else EMPTY_COLOR)
		_draw_segment(right_x, AI_COLOR if value >= i + 1 else EMPTY_COLOR)
	draw_line(Vector2(center_x, -3), Vector2(center_x, segment_size.y + 3), CENTER_COLOR, 3.0)
	_draw_label(font, "IA", Vector2(center_x + CENTER_GAP * 0.5 + side_width + LABEL_GAP, baseline))


func _draw_segment(x: float, fill: Color) -> void:
	var rect := Rect2(Vector2(x, 0), segment_size)
	draw_rect(rect, fill)
	draw_rect(rect, OUTLINE_COLOR, false, 2.0)


func _draw_label(font: Font, text: String, position_px: Vector2) -> void:
	draw_string_outline(font, position_px, text, HORIZONTAL_ALIGNMENT_LEFT, -1, label_font_size, 4, OUTLINE_COLOR)
	draw_string(font, position_px, text, HORIZONTAL_ALIGNMENT_LEFT, -1, label_font_size, LABEL_COLOR)
