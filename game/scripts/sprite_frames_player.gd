@tool
class_name SpriteFramesPlayer
extends RefCounted

## Controla o avanço de quadros de um [SpriteFrames] para nós [Control]
## (como [AnimatedTextureRect], [Hotspot] e [NoteInteraction]).

var frames: SpriteFrames = null
var animation_name: StringName = &"default"
var speed_scale: float = 1.0
var frame_index: int = 0

var _resolved_animation: StringName = &""
var _elapsed: float = 0.0
var _direction: int = 1
var _finished: bool = false


func configure(
	new_frames: SpriteFrames,
	new_animation: StringName = &"default",
	new_speed_scale: float = 1.0
) -> Texture2D:
	frames = new_frames
	animation_name = new_animation
	speed_scale = maxf(new_speed_scale, 0.01)
	_resolved_animation = _resolve_animation_name(frames, animation_name)
	reset()
	return get_current_texture()


func reset() -> void:
	frame_index = 0
	_elapsed = 0.0
	_direction = 1
	_finished = false


func is_valid() -> bool:
	return frames != null and _resolved_animation != &"" and frames.get_frame_count(_resolved_animation) > 0


func has_playable_frames() -> bool:
	return is_valid() and frames.get_frame_count(_resolved_animation) > 1 and not _finished


func get_current_texture() -> Texture2D:
	if not is_valid():
		return null
	var count := frames.get_frame_count(_resolved_animation)
	return frames.get_frame_texture(_resolved_animation, clampi(frame_index, 0, count - 1))


func advance(delta: float) -> bool:
	if not has_playable_frames() or delta <= 0.0:
		return false

	var count := frames.get_frame_count(_resolved_animation)
	var fps := frames.get_animation_speed(_resolved_animation) * speed_scale
	if fps <= 0.0:
		return false

	var loop_mode := frames.get_animation_loop_mode(_resolved_animation)
	var previous_index := frame_index
	_elapsed += delta

	var guard := 0
	while guard < 32 and not _finished:
		guard += 1
		var duration := maxf(frames.get_frame_duration(_resolved_animation, frame_index) / fps, 0.001)
		if _elapsed < duration:
			break
		_elapsed -= duration
		_step_frame(count, loop_mode)

	return frame_index != previous_index


func _step_frame(count: int, loop_mode: SpriteFrames.LoopMode) -> void:
	match loop_mode:
		SpriteFrames.LOOP_NONE:
			if frame_index + 1 >= count:
				frame_index = count - 1
				_finished = true
				_elapsed = 0.0
			else:
				frame_index += 1
		SpriteFrames.LOOP_PINGPONG:
			var next_index := frame_index + _direction
			if next_index >= count:
				_direction = -1
				frame_index = maxi(count - 2, 0)
			elif next_index < 0:
				_direction = 1
				frame_index = mini(1, count - 1)
			else:
				frame_index = next_index
		_:
			frame_index = (frame_index + 1) % count


static func _resolve_animation_name(sprite_frames: SpriteFrames, requested: StringName) -> StringName:
	if sprite_frames == null:
		return &""
	if requested != &"" and sprite_frames.has_animation(requested):
		return requested
	if sprite_frames.has_animation(&"default"):
		return &"default"
	var names := sprite_frames.get_animation_names()
	if names.size() > 0:
		return StringName(names[0])
	return &""
