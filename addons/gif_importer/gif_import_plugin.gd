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
	return 2


func _can_import_threaded() -> bool:
	return false


## GIFs dentro desta pasta são retratos de personagem: o fundo branco sai por padrão.
const CHARACTERS_FOLDER := "res://game/dialogic/characters/"


func _get_import_options(path: String, _preset_index: int) -> Array[Dictionary]:
	return [
		{
			# O WigglyPaint exporta o desenho com fundo branco. Ligado, o branco de fora
			# do personagem vira transparente e o fundo do jogo aparece atrás dele.
			"name": "remover_fundo_branco",
			"default_value": path.begins_with(CHARACTERS_FOLDER),
		},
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

	if bool(options.get("remover_fundo_branco", false)):
		_remove_white_background(decoded["frames"], int(decoded["width"]), int(decoded["height"]))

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


## Deixa transparente o fundo branco que encosta nas laterais (esquerda e direita) do GIF.
## O branco dentro do personagem (rosto, camisa) fica, porque o traço o cerca.
## A parte de cima não entra: o cabelo costuma ser cortado pela borda de cima.
## Um pixel só some se for fundo em todos os quadros. Assim, se o traço tremido
## abre uma fresta num quadro, o corpo não pisca transparente.
func _remove_white_background(frames: Array, width: int, height: int) -> void:
	var is_background := PackedByteArray()
	is_background.resize(width * height)
	is_background.fill(1)
	for frame_data in frames:
		var pixels: PackedByteArray = (frame_data["image"] as Image).get_data()
		var reached := _flood_white_from_sides(pixels, width, height)
		for i in is_background.size():
			is_background[i] = is_background[i] & reached[i]

	for frame_data in frames:
		var pixels: PackedByteArray = (frame_data["image"] as Image).get_data()
		for i in is_background.size():
			if is_background[i] == 1:
				# Cor preta e transparente: o filtro da textura não puxa um contorno branco no traço.
				pixels[i * 4] = 0
				pixels[i * 4 + 1] = 0
				pixels[i * 4 + 2] = 0
				pixels[i * 4 + 3] = 0
		frame_data["image"] = Image.create_from_data(width, height, false, Image.FORMAT_RGBA8, pixels)


## Marca com 1 todo pixel branco ligado às laterais por outros pixels brancos.
func _flood_white_from_sides(pixels: PackedByteArray, width: int, height: int) -> PackedByteArray:
	var reached := PackedByteArray()
	reached.resize(width * height)
	var to_visit := PackedInt32Array()
	for y in height:
		to_visit.append(y * width)
		to_visit.append(y * width + width - 1)

	while not to_visit.is_empty():
		var index: int = to_visit[to_visit.size() - 1]
		to_visit.resize(to_visit.size() - 1)
		if reached[index] == 1 or not _is_white(pixels, index):
			continue
		reached[index] = 1
		var x := index % width
		if x > 0:
			to_visit.append(index - 1)
		if x < width - 1:
			to_visit.append(index + 1)
		if index >= width:
			to_visit.append(index - width)
		if index + width < reached.size():
			to_visit.append(index + width)
	return reached


func _is_white(pixels: PackedByteArray, index: int) -> bool:
	var offset := index * 4
	if pixels[offset + 3] == 0:
		return true
	return pixels[offset] >= 240 and pixels[offset + 1] >= 240 and pixels[offset + 2] >= 240
