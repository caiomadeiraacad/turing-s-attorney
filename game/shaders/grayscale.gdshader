shader_type canvas_item;

// Tons de cinza para os quadros em preto e branco da abertura.
uniform float amount : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float gray = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	COLOR.rgb = mix(COLOR.rgb, vec3(gray), amount);
}
