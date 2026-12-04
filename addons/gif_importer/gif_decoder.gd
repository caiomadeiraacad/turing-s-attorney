@tool
class_name GifDecoder
extends RefCounted

## Decodificador GIF87a/GIF89a em GDScript puro.
## Produz quadros RGBA8 já compostos (paleta global/local, transparência,
## métodos de descarte 0-3, entrelaçamento de 4 passos e atraso por quadro).

const _MAX_LZW_CODES := 4096
const _INTERLACE_STARTS := [0, 4, 2, 1]
const _INTERLACE_STEPS := [8, 8, 4, 2]


## Decodifica os bytes de um arquivo .gif.
## Retorna um Dictionary com:
## - "error": Error (OK em caso de sucesso)
## - "error_message": String
## - "width": int
## - "height": int
## - "frames": Array[Dictionary] ({ "image": Image, "delay": float })
## - "has_loop_ext": bool
## - "loop": bool
static func decode(data: PackedByteArray, default_frame_delay: float = 0.1) -> Dictionary:
	var result := {
		"error": OK,
		"error_message": "",
		"width": 0,
		"height": 0,
		"frames": [],
		"has_loop_ext": false,
		"loop": true,
	}

	if data.size() < 14:
		return _fail(result, ERR_FILE_CORRUPT, "GIF muito curto.")

	var header := data.slice(0, 6).get_string_from_ascii()
	if header != "GIF87a" and header != "GIF89a":
		return _fail(result, ERR_FILE_UNRECOGNIZED, "Cabeçalho GIF inválido: %s" % header)

	var canvas_width: int = data[6] | (data[7] << 8)
	var canvas_height: int = data[8] | (data[9] << 8)
	if canvas_width <= 0 or canvas_height <= 0:
		return _fail(result, ERR_FILE_CORRUPT, "Dimensões GIF inválidas: %dx%d" % [canvas_width, canvas_height])

	var packed: int = data[10]
	var has_gct: bool = (packed & 0x80) != 0
	var gct_count: int = 1 << ((packed & 0x07) + 1)
	var pos := 13

	var gct := PackedByteArray()
	if has_gct:
		var gct_bytes := gct_count * 3
		if pos + gct_bytes > data.size():
			return _fail(result, ERR_FILE_CORRUPT, "Tabela de cores global truncada.")
		gct = data.slice(pos, pos + gct_bytes)
		pos += gct_bytes

	var canvas := PackedByteArray()
	canvas.resize(canvas_width * canvas_height * 4)

	var frames: Array[Dictionary] = []
	var has_loop_ext := false
	var loop_count := 0

	var disposal := 0
	var has_transparency := false
	var transparent_index := 0
	var delay_cs := 0
	var fallback_delay := maxf(default_frame_delay, 0.01)

	while pos < data.size():
		var introducer: int = data[pos]
		pos += 1

		if introducer == 0x3B:
			break
		elif introducer == 0x00:
			continue
		elif introducer == 0x21:
			if pos >= data.size():
				break
			var ext_label: int = data[pos]
			pos += 1

			if ext_label == 0xF9:
				if pos >= data.size():
					return _fail(result, ERR_FILE_CORRUPT, "Graphic Control Extension truncada.")
				var block_size: int = data[pos]
				pos += 1
				if block_size >= 4 and pos + block_size <= data.size():
					var gce_packed: int = data[pos]
					disposal = (gce_packed >> 2) & 0x07
					has_transparency = (gce_packed & 0x01) != 0
					delay_cs = data[pos + 1] | (data[pos + 2] << 8)
					transparent_index = data[pos + 3]
				pos = mini(pos + block_size, data.size())
				pos = _skip_sub_blocks(data, pos)
			elif ext_label == 0xFF:
				if pos >= data.size():
					break
				var app_block_size: int = data[pos]
				pos += 1
				var app_id := ""
				if pos + app_block_size <= data.size():
					app_id = data.slice(pos, pos + app_block_size).get_string_from_ascii()
				pos = mini(pos + app_block_size, data.size())
				var app_sub := _read_sub_blocks(data, pos)
				pos = app_sub["next_pos"]
				var sub_bytes: PackedByteArray = app_sub["bytes"]
				if (app_id == "NETSCAPE2.0" or app_id == "ANIMEXTS1.0") and sub_bytes.size() >= 3 and sub_bytes[0] == 1:
					has_loop_ext = true
					loop_count = sub_bytes[1] | (sub_bytes[2] << 8)
			else:
				pos = _skip_sub_blocks(data, pos)
		elif introducer == 0x2C:
			if pos + 9 > data.size():
				return _fail(result, ERR_FILE_CORRUPT, "Image Descriptor truncado.")

			var left: int = data[pos] | (data[pos + 1] << 8)
			var top: int = data[pos + 2] | (data[pos + 3] << 8)
			var fw: int = data[pos + 4] | (data[pos + 5] << 8)
			var fh: int = data[pos + 6] | (data[pos + 7] << 8)
			var ipacked: int = data[pos + 8]
			pos += 9

			var has_lct: bool = (ipacked & 0x80) != 0
			var interlaced: bool = (ipacked & 0x40) != 0
			var color_table := gct
			if has_lct:
				var lct_bytes := (1 << ((ipacked & 0x07) + 1)) * 3
				if pos + lct_bytes > data.size():
					return _fail(result, ERR_FILE_CORRUPT, "Tabela de cores local truncada.")
				color_table = data.slice(pos, pos + lct_bytes)
				pos += lct_bytes

			if pos >= data.size():
				return _fail(result, ERR_FILE_CORRUPT, "Dados LZW ausentes.")
			var min_code_size: int = data[pos]
			pos += 1
			if min_code_size < 2 or min_code_size > 8:
				return _fail(result, ERR_FILE_CORRUPT, "LZW min_code_size inválido: %d" % min_code_size)

			var lzw_read := _read_sub_blocks(data, pos)
			pos = lzw_read["next_pos"]
			var lzw_bytes: PackedByteArray = lzw_read["bytes"]

			var expected_pixels := fw * fh
			if expected_pixels <= 0:
				disposal = 0
				has_transparency = false
				transparent_index = 0
				delay_cs = 0
				continue

			var indices := _decompress_lzw(lzw_bytes, min_code_size, expected_pixels)

			var previous_canvas := PackedByteArray()
			if disposal == 3:
				previous_canvas = canvas.duplicate()

			_composite_frame(
				canvas,
				canvas_width,
				canvas_height,
				indices,
				color_table,
				left,
				top,
				fw,
				fh,
				interlaced,
				has_transparency,
				transparent_index
			)

			var img := Image.create_from_data(canvas_width, canvas_height, false, Image.FORMAT_RGBA8, canvas.duplicate())
			var frame_delay := (float(delay_cs) / 100.0) if delay_cs > 0 else fallback_delay
			frames.append({
				"image": img,
				"delay": maxf(frame_delay, 0.01),
			})

			if disposal == 2:
				_clear_rect(canvas, canvas_width, canvas_height, left, top, fw, fh)
			elif disposal == 3:
				canvas = previous_canvas

			disposal = 0
			has_transparency = false
			transparent_index = 0
			delay_cs = 0
		else:
			return _fail(result, ERR_FILE_CORRUPT, "Bloco GIF desconhecido: 0x%02X na posição %d." % [introducer, pos - 1])

	if frames.is_empty():
		return _fail(result, ERR_FILE_CORRUPT, "GIF não contém nenhum quadro.")

	result["width"] = canvas_width
	result["height"] = canvas_height
	result["frames"] = frames
	result["has_loop_ext"] = has_loop_ext
	result["loop"] = (loop_count == 0) if has_loop_ext else (frames.size() > 1)
	return result


static func _fail(result: Dictionary, err: Error, message: String) -> Dictionary:
	result["error"] = err
	result["error_message"] = message
	return result


static func _skip_sub_blocks(data: PackedByteArray, pos: int) -> int:
	while pos < data.size():
		var block_len: int = data[pos]
		pos += 1
		if block_len == 0:
			break
		pos = mini(pos + block_len, data.size())
	return pos


static func _read_sub_blocks(data: PackedByteArray, start_pos: int) -> Dictionary:
	var scan := start_pos
	var total_len := 0
	while scan < data.size():
		var block_len: int = data[scan]
		scan += 1
		if block_len == 0:
			break
		var available := mini(block_len, data.size() - scan)
		total_len += available
		scan += available

	var out := PackedByteArray()
	out.resize(total_len)

	var pos := start_pos
	var write_pos := 0
	while pos < data.size():
		var block_len: int = data[pos]
		pos += 1
		if block_len == 0:
			break
		var available := mini(block_len, data.size() - pos)
		for i in range(available):
			out[write_pos + i] = data[pos + i]
		write_pos += available
		pos += available

	return {
		"bytes": out,
		"next_pos": pos,
	}


static func _decompress_lzw(lzw_bytes: PackedByteArray, min_code_size: int, expected_pixels: int) -> PackedByteArray:
	var output := PackedByteArray()
	output.resize(expected_pixels)

	var clear_code: int = 1 << min_code_size
	var eoi_code: int = clear_code + 1
	var code_size: int = min_code_size + 1
	var code_mask: int = (1 << code_size) - 1
	var next_code: int = eoi_code + 1

	var prefix := PackedInt32Array()
	prefix.resize(_MAX_LZW_CODES)
	var suffix := PackedInt32Array()
	suffix.resize(_MAX_LZW_CODES)
	var stack := PackedInt32Array()
	stack.resize(_MAX_LZW_CODES)

	for i in range(clear_code):
		prefix[i] = -1
		suffix[i] = i

	var byte_pos := 0
	var lzw_size := lzw_bytes.size()
	var bit_buf := 0
	var bit_count := 0

	var out_pos := 0
	var prev_code := -1
	var first_char := 0

	while out_pos < expected_pixels:
		while bit_count < code_size:
			if byte_pos >= lzw_size:
				return output
			bit_buf |= lzw_bytes[byte_pos] << bit_count
			byte_pos += 1
			bit_count += 8

		var code: int = bit_buf & code_mask
		bit_buf >>= code_size
		bit_count -= code_size

		if code == clear_code:
			code_size = min_code_size + 1
			code_mask = (1 << code_size) - 1
			next_code = eoi_code + 1
			prev_code = -1
			continue

		if code == eoi_code:
			break

		if prev_code == -1:
			if code >= next_code:
				break
			output[out_pos] = suffix[code]
			out_pos += 1
			prev_code = code
			first_char = suffix[code]
			continue

		var in_code := code
		var stack_top := 0

		if code >= next_code:
			if code > next_code:
				break
			stack[stack_top] = first_char
			stack_top += 1
			code = prev_code

		while code >= clear_code and stack_top < _MAX_LZW_CODES:
			stack[stack_top] = suffix[code]
			stack_top += 1
			code = prefix[code]

		first_char = suffix[code]
		if stack_top < _MAX_LZW_CODES:
			stack[stack_top] = first_char
			stack_top += 1

		while stack_top > 0 and out_pos < expected_pixels:
			stack_top -= 1
			output[out_pos] = stack[stack_top]
			out_pos += 1

		if next_code < _MAX_LZW_CODES:
			prefix[next_code] = prev_code
			suffix[next_code] = first_char
			next_code += 1
			if next_code > code_mask and code_size < 12:
				code_size += 1
				code_mask = (1 << code_size) - 1

		prev_code = in_code

	return output


static func _composite_frame(
	canvas: PackedByteArray,
	canvas_width: int,
	canvas_height: int,
	indices: PackedByteArray,
	color_table: PackedByteArray,
	left: int,
	top: int,
	fw: int,
	fh: int,
	interlaced: bool,
	has_transparency: bool,
	transparent_index: int
) -> void:
	var ct_size := color_table.size()
	if ct_size < 3:
		return

	var row_map := PackedInt32Array()
	if interlaced:
		row_map.resize(fh)
		var src_row := 0
		for pass_idx in range(4):
			var y: int = _INTERLACE_STARTS[pass_idx]
			var step: int = _INTERLACE_STEPS[pass_idx]
			while y < fh and src_row < fh:
				row_map[src_row] = y
				src_row += 1
				y += step

	var src_idx := 0
	for y in range(fh):
		var dst_y: int = top + (row_map[y] if interlaced else y)
		if dst_y < 0 or dst_y >= canvas_height:
			src_idx += fw
			continue

		var dst_row_offset := (dst_y * canvas_width + left) * 4
		for x in range(fw):
			var color_idx: int = indices[src_idx]
			src_idx += 1
			if has_transparency and color_idx == transparent_index:
				continue
			var dst_x := left + x
			if dst_x < 0 or dst_x >= canvas_width:
				continue
			var ct_offset := color_idx * 3
			if ct_offset + 2 >= ct_size:
				continue
			var dst_offset := dst_row_offset + x * 4
			canvas[dst_offset] = color_table[ct_offset]
			canvas[dst_offset + 1] = color_table[ct_offset + 1]
			canvas[dst_offset + 2] = color_table[ct_offset + 2]
			canvas[dst_offset + 3] = 255


static func _clear_rect(
	canvas: PackedByteArray,
	canvas_width: int,
	canvas_height: int,
	left: int,
	top: int,
	fw: int,
	fh: int
) -> void:
	var x0 := clampi(left, 0, canvas_width)
	var y0 := clampi(top, 0, canvas_height)
	var x1 := clampi(left + fw, 0, canvas_width)
	var y1 := clampi(top + fh, 0, canvas_height)
	if x0 == 0 and y0 == 0 and x1 == canvas_width and y1 == canvas_height:
		canvas.fill(0)
		return
	for y in range(y0, y1):
		var start := (y * canvas_width + x0) * 4
		var stop := (y * canvas_width + x1) * 4
		for i in range(start, stop):
			canvas[i] = 0
