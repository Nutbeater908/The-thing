shader_type canvas_item;
render_mode unshaded;
uniform sampler2D edge_texture : source_color, repeat_enable, filter_linear;
uniform sampler2D left_profile : source_color, repeat_disable, filter_linear;
uniform sampler2D right_profile : source_color, repeat_disable, filter_linear;
uniform vec2 extent = vec2(100.0, 18.0);
uniform float transition_width = 12.0;
uniform float correction_limit = 0.156862745;
varying vec2 local_pixel;
varying vec4 vertex_tint;
void vertex() { local_pixel = VERTEX; vertex_tint = COLOR; }
void fragment() {
 vec2 tile_size = vec2(textureSize(edge_texture, 0));
 vec2 uv = local_pixel / tile_size;
 vec4 raw = texture(edge_texture, uv);
 float y = local_pixel.y / max(extent.y, 1.0);
 vec3 left_delta = clamp(texture(left_profile, vec2(0.5, y)).rgb - texture(edge_texture, vec2(0.5 / tile_size.x, uv.y)).rgb, vec3(-correction_limit), vec3(correction_limit));
 vec3 right_delta = clamp(texture(right_profile, vec2(0.5, y)).rgb - texture(edge_texture, vec2((extent.x - 0.5) / tile_size.x, uv.y)).rgb, vec3(-correction_limit), vec3(correction_limit));
 float band = min(transition_width, extent.x * 0.5);
 float wl = pow(clamp(1.0 - local_pixel.x / max(band, 0.001), 0.0, 1.0), 2.0);
 float wr = pow(clamp(1.0 - (extent.x - local_pixel.x) / max(band, 0.001), 0.0, 1.0), 2.0);
 COLOR = vec4(clamp(raw.rgb + left_delta * wl + right_delta * wr, vec3(0.0), vec3(1.0)), raw.a) * vertex_tint;
}
