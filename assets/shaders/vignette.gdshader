shader_type canvas_item;

uniform vec4 tint : source_color = vec4(0.02, 0.01, 0.02, 0.72);
uniform float inner : hint_range(0.0, 1.0) = 0.34;
uniform float outer : hint_range(0.0, 1.0) = 0.82;

void fragment() {
	vec2 uv = UV - 0.5;
	float d = length(uv * vec2(1.28, 1.0));
	float v = smoothstep(inner, outer, d);
	COLOR = vec4(tint.rgb, tint.a * v);
}
