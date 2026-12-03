class_name InteractionCursor
extends Object

## Normal: mão aberta maior. Investigação: lupa, ainda maior, para pistas e provas.
enum Kind { NORMAL, INVESTIGACAO }

const NORMAL_TEXTURE := preload("res://assets/kenney_cursor-pack/PNG/Outline/Default/gauntlet_open.png")
const INVESTIGATE_TEXTURE := preload("res://assets/kenney_cursor-pack/PNG/Outline/Default/zoom.png")

const NORMAL_SIZE := Vector2(40, 40)
const INVESTIGATE_SIZE := Vector2(40, 40)
## Escala em que a lupa de investigação nasce. 1 seria o tamanho base.
const INVESTIGATE_SCALE := 0.8

## Ponto de clique na arte de 32px da luva aberta. Escala junto com o tamanho final.
const NORMAL_HOTSPOT := Vector2(9, 4)
## Centro da lente na arte de 32px. A borda de cima e a da esquerda fecham em torno deste pixel.
const INVESTIGATE_HOTSPOT := Vector2(13, 13)

## O cursor do sistema aceita no máximo 128px no navegador. Acima disso a imagem é recusada.
const _MAX_CURSOR_PX := 128

static var _cache: Dictionary = {}


## Cada desenho fica num formato diferente. O tamanho é o base do tipo vezes [param scale].
static func apply(control: Control, kind: Kind, scale: float, active: bool) -> void:
	if not active:
		control.mouse_default_cursor_shape = Control.CURSOR_ARROW
		return
	var proportions := _pixel_size(base_size(kind) * scale)
	Input.set_custom_mouse_cursor(
		_scaled(_texture_for(kind), proportions),
		_input_shape(kind),
		_scaled_hotspot(_texture_for(kind), _hotspot_for(kind), proportions)
	)
	control.mouse_default_cursor_shape = shape_for(kind)


static func base_size(kind: Kind) -> Vector2:
	if kind == Kind.INVESTIGACAO:
		return INVESTIGATE_SIZE
	return NORMAL_SIZE


static func shape_for(kind: Kind) -> Control.CursorShape:
	if kind == Kind.INVESTIGACAO:
		return Control.CURSOR_HELP
	return Control.CURSOR_POINTING_HAND


static func _input_shape(kind: Kind) -> Input.CursorShape:
	if kind == Kind.INVESTIGACAO:
		return Input.CURSOR_HELP
	return Input.CURSOR_POINTING_HAND


static func _texture_for(kind: Kind) -> Texture2D:
	if kind == Kind.INVESTIGACAO:
		return INVESTIGATE_TEXTURE
	return NORMAL_TEXTURE


static func _hotspot_for(kind: Kind) -> Vector2:
	if kind == Kind.INVESTIGACAO:
		return INVESTIGATE_HOTSPOT
	return NORMAL_HOTSPOT


static func _pixel_size(proportions: Vector2) -> Vector2:
	return Vector2(
		clampf(roundf(proportions.x), 1.0, _MAX_CURSOR_PX),
		clampf(roundf(proportions.y), 1.0, _MAX_CURSOR_PX)
	)


static func _scaled(texture: Texture2D, proportions: Vector2) -> Texture2D:
	var target := Vector2i(roundi(proportions.x), roundi(proportions.y))
	var key := "%d:%d:%d" % [texture.get_rid().get_id(), target.x, target.y]
	if _cache.has(key):
		return _cache[key]
	var image := texture.get_image()
	if image.get_size() != target:
		image.resize(target.x, target.y, Image.INTERPOLATE_NEAREST)
	var scaled := ImageTexture.create_from_image(image)
	_cache[key] = scaled
	return scaled


static func _scaled_hotspot(texture: Texture2D, hotspot: Vector2, proportions: Vector2) -> Vector2:
	var source := texture.get_size()
	if source.x <= 0.0 or source.y <= 0.0:
		return hotspot
	return Vector2(
		hotspot.x * proportions.x / source.x,
		hotspot.y * proportions.y / source.y
	)
