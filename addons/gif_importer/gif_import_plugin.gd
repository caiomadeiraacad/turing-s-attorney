@tool
extends EditorImportPlugin

const _GifDecoder := preload("res://addons/gif_importer/gif_decoder.gd")

enum ImportLoopMode {
	AUTO = 0,
	LOOP_LINEAR = 1,
	LOOP_NONE = 2,
	LOOP_PINGPONG = 3,
}


func _get_importer_name() -> String:
	return "turings_attorney.gif_sprite_frames"


func _get_visible_name() -> String:
	return "GIF SpriteFrames"


func _get_recognized_extensions() -> PackedStringArray:
	return PackedStringArray(["gif"])


func _get_save_extension() -> String:
	return "res"


func _get_resource_type() -> String:
	return "SpriteFrames"


func _get_preset_count() -> int:
	return 1


func _get_preset_name(_preset_index: int) -> String:
	return "Default"


func _get_priority() -> float:
	return 1.0


func _get_import_order() -> int:
	return 0


func _get_format_version() -> int:
	return 1


func _can_import_threaded() -> bool:
	return false


func _get_import_options(_path: String, _preset_index: int) -> Array[Dictionary]:
	return [
		{
			"name": "loop_mode",
			"default_value": ImportLoopMode.AUTO,
			"property_hint": PROPERTY_HINT_ENUM,
			"hint_string": "Auto (GIF),Loop,One-Shot,Ping-Pong",
		},
		{
			"name": "default_frame_delay",
			"default_value": 0.1,
			"property_hint": PROPERTY_HINT_RANGE,
			"hint_string": "0.01,5.0,0.01,or_greater",
		},
		{
			"name": "speed_scale",
			"default_value": 1.0,
			"property_hint": PROPERTY_HINT_RANGE,
			"hint_string": "0.1,10.0,0.05,or_greater",
		},
	]


func _get_option_visibility(_path: String, _option_name: StringName, _options: Dictionary) -> bool:
	return true


func _import(
	source_file: String,
	save_path: String,
	options: Dictionary,
	_platform_variants: Array[String],
	_gen_files: Array[String]
) -> Error:
	var bytes := FileAccess.get_file_as_bytes(source_file)
	if bytes.is_empty():
		var open_err := FileAccess.get_open_error()
		push_error("GifImportPlugin: falha ao ler '%s' (%s)." % [source_file, error_string(open_err)])
		return open_err if open_err != OK else ERR_FILE_CORRUPT

	var default_delay: float = maxf(float(options.get("default_frame_delay", 0.1)), 0.01)
	var decoded := _GifDecoder.decode(bytes, default_delay)
	if decoded["error"] != OK:
		push_error("GifImportPlugin: erro ao decodificar '%s': %s" % [source_file, decoded["error_message"]])
		return decoded["error"]

	var sprite_frames := SpriteFrames.new()
	var anim := &"default"
	if not sprite_frames.has_animation(anim):
		sprite_frames.add_animation(anim)

	var speed: float = maxf(float(options.get("speed_scale", 1.0)), 0.01)
	# Com FPS = 1.0 * speed_scale, a duration relativa de cada quadro equivale a segundos.
	sprite_frames.set_animation_speed(anim, speed)

	var resolved_loop := _resolve_loop_mode(int(options.get("loop_mode", ImportLoopMode.AUTO)), bool(decoded["loop"]))
	sprite_frames.set_animation_loop_mode(anim, resolved_loop)

	var frames: Array = decoded["frames"]
	for frame_data in frames:
		var img: Image = frame_data["image"]
		var delay: float = frame_data["delay"]
		var tex := ImageTexture.create_from_image(img)
		sprite_frames.add_frame(anim, tex, delay)

	var target := "%s.%s" % [save_path, _get_save_extension()]
	return ResourceSaver.save(sprite_frames, target, ResourceSaver.FLAG_COMPRESS)


func _resolve_loop_mode(option_value: int, gif_loops: bool) -> SpriteFrames.LoopMode:
	match option_value:
		ImportLoopMode.LOOP_LINEAR:
			return SpriteFrames.LOOP_LINEAR
		ImportLoopMode.LOOP_NONE:
			return SpriteFrames.LOOP_NONE
		ImportLoopMode.LOOP_PINGPONG:
			return SpriteFrames.LOOP_PINGPONG
		_:
			return SpriteFrames.LOOP_LINEAR if gif_loops else SpriteFrames.LOOP_NONE
