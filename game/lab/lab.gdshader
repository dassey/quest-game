// Level surfaces: colour texture x baked light. Nothing is lit at run time, which keeps the Quest fast.
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D emission_tex : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec3 emission = vec3(0.0);
uniform sampler2D light_tex : filter_linear_mipmap, repeat_disable;
uniform float exposure = 4.0;
void fragment() {
	vec3 l = texture(light_tex, UV2).rgb;   // stored as sqrt(light / 4)
	vec3 c = texture(albedo_tex, UV).rgb * albedo.rgb * l * l * 4.0 * exposure + texture(emission_tex, UV).rgb * emission;
	ALBEDO = c / (1.0 + c * 0.35);   // soften the brightest spots
}
