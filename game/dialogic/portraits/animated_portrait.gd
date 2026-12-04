@tool
extends DialogicPortrait

## Cena padrão de retrato do Dialogic com suporte a imagens estáticas (Texture2D)
## e animações (SpriteFrames, incluindo arquivos .gif importados pelo plugin).

@export_group("Main")
@export_file("*.png", "*.webp", "*.svg", "*.jpg", "*.jpeg", "*.gif", "*.tres", "*.res") var image := ""

@export_group("Animation")
## Quando true, anima apenas enquanto o texto do personagem está sendo revelado
## (estilo Ace Attorney) e pausa no [member idle_frame] quando o texto termina.
@export var animate_only_while_talking := false
## Quadro exibido quando a animação está pausada entre falas.
@export var idle_frame := 0
## Nome da animação no SpriteFrames. Em GIFs importados é sempre "default".
@export var animation_name := "default"
## Multiplicador de velocidade da animação para esta pose.
@export_range(0.1, 4.0, 0.05, "or_greater") var speed_scale := 1.0

var _using_animated := false
var _covered_rect := Rect2()
var _active_animation := &"default"
var _mirrored := false
var _signals_connected := false


func _exit_tree() -> void:
	_disconnect_text_signals()


func _update_portrait(passed_character: DialogicCharacter, passed_portrait: String) -> void:
	apply_character_and_portrait(passed_character, passed_portrait)

	var static_node := $Portrait as Sprite2D
	var anim_node := $AnimatedSprite as AnimatedSprite2D

	var resolved_path := _resolve_image_path(image)
	var resource: Resource = load(resolved_path) if not resolved_path.is_empty() else null

	if resource is SpriteFrames:
		_apply_sprite_frames(static_node, anim_node, resource as SpriteFrames)
	else:
		_apply_static_texture(static_node, anim_node, resolved_path)


func _get_covered_rect() -> Rect2:
	if _using_animated:
		return _covered_rect
	return super._get_covered_rect()


func _set_mirror(mirror: bool) -> void:
	_mirrored = mirror
	if _using_animated:
		var anim_node := $AnimatedSprite as AnimatedSprite2D
		if anim_node != null:
			anim_node.flip_h = mirror
	else:
		super._set_mirror(mirror)


func _resolve_image_path(texture_path: String) -> String:
	if not texture_path.is_empty() and ResourceLoader.exists(texture_path):
		return texture_path
	if character != null and character.portraits.has(portrait):
		var legacy_path: String = str(character.portraits[portrait].get("image", ""))
		if not legacy_path.is_empty() and ResourceLoader.exists(legacy_path):
			return legacy_path
	return ""


func _apply_static_texture(static_node: Sprite2D, anim_node: AnimatedSprite2D, texture_path: String) -> void:
	_using_animated = false
	_covered_rect = Rect2()
	_disconnect_text_signals()

	anim_node.stop()
	anim_node.sprite_frames = null
	anim_node.visible = false

	static_node.visible = true
	apply_texture(static_node, texture_path)
	static_node.flip_h = _mirrored


func _apply_sprite_frames(static_node: Sprite2D, anim_node: AnimatedSprite2D, frames: SpriteFrames) -> void:
	_using_animated = true
	set_meta("texture_holder_node", null)

	static_node.texture = null
	static_node.visible = false

	anim_node.visible = true
	anim_node.centered = false
	anim_node.scale = Vector2.ONE
	anim_node.sprite_frames = frames
	anim_node.speed_scale = maxf(speed_scale, 0.01)
	anim_node.flip_h = _mirrored

	_active_animation = _pick_animation(frames)
	_covered_rect = Rect2()
	if _active_animation != &"" and frames.get_frame_count(_active_animation) > 0:
		var first_tex := frames.get_frame_texture(_active_animation, 0)
		if first_tex != null:
			var frame_size := first_tex.get_size()
			anim_node.position = frame_size * Vector2(-0.5, -1.0)
			_covered_rect = Rect2(anim_node.position, frame_size)
		else:
			anim_node.position = Vector2.ZERO
	else:
		anim_node.position = Vector2.ZERO
		anim_node.stop()
		return

	if Engine.is_editor_hint() or not animate_only_while_talking:
		_disconnect_text_signals()
		anim_node.play(_active_animation)
		return

	_connect_text_signals()
	if _is_currently_talking():
		anim_node.play(_active_animation)
	else:
		_show_idle_frame()


func _pick_animation(frames: SpriteFrames) -> StringName:
	if not animation_name.is_empty():
		var requested := StringName(animation_name)
		if frames.has_animation(requested):
			return requested
	if frames.has_animation(&"default"):
		return &"default"
	var names := frames.get_animation_names()
	if names.size() > 0:
		return StringName(names[0])
	return &""


func _get_dialogic() -> Node:
	if Engine.is_editor_hint():
		return null
	return DialogicUtil.autoload()


func _connect_text_signals() -> void:
	if _signals_connected:
		return
	var dialogic := _get_dialogic()
	if dialogic == null or dialogic.get("Text") == null:
		return
	var text_subsystem: Object = dialogic.get("Text")
	if not text_subsystem.text_started.is_connected(_on_text_started):
		text_subsystem.text_started.connect(_on_text_started)
	if not text_subsystem.text_finished.is_connected(_on_text_finished):
		text_subsystem.text_finished.connect(_on_text_finished)
	_signals_connected = true


func _disconnect_text_signals() -> void:
	if not _signals_connected:
		return
	_signals_connected = false
	var dialogic := _get_dialogic()
	if dialogic == null or not is_instance_valid(dialogic) or dialogic.get("Text") == null:
		return
	var text_subsystem: Object = dialogic.get("Text")
	if text_subsystem.text_started.is_connected(_on_text_started):
		text_subsystem.text_started.disconnect(_on_text_started)
	if text_subsystem.text_finished.is_connected(_on_text_finished):
		text_subsystem.text_finished.disconnect(_on_text_finished)


func _is_currently_talking() -> bool:
	var dialogic := _get_dialogic()
	if dialogic == null or dialogic.get("Text") == null:
		return false
	if dialogic.current_state != DialogicGameHandler.States.REVEALING_TEXT:
		return false
	return dialogic.Text.get_current_speaker() == character


func _on_text_started(info: Dictionary) -> void:
	if not _using_animated or _active_animation == &"":
		return
	var anim_node := $AnimatedSprite as AnimatedSprite2D
	if anim_node == null or anim_node.sprite_frames == null:
		return
	if info.get("character") == character:
		anim_node.play(_active_animation)
	else:
		_show_idle_frame()


func _on_text_finished(_info: Dictionary) -> void:
	if not _using_animated:
		return
	_show_idle_frame()


func _show_idle_frame() -> void:
	var anim_node := $AnimatedSprite as AnimatedSprite2D
	if anim_node == null or anim_node.sprite_frames == null or _active_animation == &"":
		return
	var count := anim_node.sprite_frames.get_frame_count(_active_animation)
	if count <= 0:
		anim_node.stop()
		return
	anim_node.animation = _active_animation
	anim_node.stop()
	anim_node.set_frame_and_progress(clampi(idle_frame, 0, count - 1), 0.0)
