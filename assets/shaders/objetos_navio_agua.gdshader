shader_type canvas_item;
// Navio 3D com textura na água (scripts/world/objetos_3d.gd). Igual a harbor_pixel_moored.gdshader,
// mas para arte de qualquer largura e com o desenho deslocado (`shift`) do pivô do nó: os últimos
// pixels do casco ficam dentro d'água, a linha d'água ondula com espuma e o navio balança 1 pixel.

// Pé do casco em cada coluna da arte: (y + 176) / 255, y a partir do pivô.
uniform sampler2D hull_bottom : filter_nearest;
uniform float columns = 512.0;
// Coluna do pivô dentro da arte.
uniform float half = 256.0;
// Onde o pivô da arte foi desenhado, a partir do nó.
uniform vec2 shift = vec2(0.0);
// Barco pequeno (filho na vaga, y-sort aninhado): o VERTEX do filho não chega relativo ao filho, então
// o ponto da arte sai do UV da textura (UV * tamanho - pivô), que não depende de onde o nó está.
uniform bool por_uv = false;
uniform vec2 tamanho = vec2(512.0);
uniform vec2 pivo = vec2(256.0);
uniform float depth = 11.0;
uniform float phase = 0.0;
uniform vec4 water : source_color = vec4(0.11, 0.24, 0.27, 1.0);
uniform vec4 foam : source_color = vec4(0.80, 0.90, 0.86, 1.0);

varying vec2 local;
varying float bob;

void vertex() {
	local = por_uv ? UV * tamanho - pivo : VERTEX - shift;
	bob = floor(sin(TIME * 1.1 + phase) * 1.4 + 0.5);
	VERTEX.y += bob;
}

void fragment() {
	float column = floor(local.x) + half;
	float bottom = floor(texture(hull_bottom, vec2((column + 0.5) / columns, 0.5)).r * 255.0 + 0.5) - 176.0;
	float swell = floor(sin(TIME * 1.7 + floor(local.x / 3.0) * 0.8 + phase) * 0.9 + 0.5);
	float surface = bottom - depth + swell - bob;
	float under = floor(local.y) - surface;
	if (COLOR.a > 0.0 && under >= 0.0 && column >= 0.0 && column < columns) {
		float t = clamp(under / depth, 0.0, 1.0);
		COLOR.rgb = mix(COLOR.rgb, water.rgb, 0.55 + 0.4 * t);
		COLOR.a *= 0.8 - 0.55 * t;
		if (under < 1.0) {
			COLOR = vec4(foam.rgb, 0.85);
		}
	}
}
