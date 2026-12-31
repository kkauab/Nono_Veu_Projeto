shader_type canvas_item;
// Troca de paleta das Irmãs do Eco. A folha sai na linha 0 (ouro velho: a que diz o que foi);
// linha = 1 pinta de violeta (a que diz o que poderia ter sido). A cor da folha é procurada na linha 0
// da paleta e trocada pela mesma coluna da linha pedida. O modulate (clarão de dano, morte) continua valendo.
// Usar com texture_filter = Nearest.

uniform sampler2D paleta : filter_nearest, repeat_disable;
uniform int linha = 0;

varying vec4 tinta;

void vertex() {
	tinta = COLOR;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (linha > 0 && c.a > 0.5) {
		int n = textureSize(paleta, 0).x;
		for (int i = 0; i < n; i++) {
			vec3 d = abs(texelFetch(paleta, ivec2(i, 0), 0).rgb - c.rgb);
			if (max(d.r, max(d.g, d.b)) < 0.0019) {
				c.rgb = texelFetch(paleta, ivec2(i, linha), 0).rgb;
				break;
			}
		}
	}
	COLOR = c * tinta;
}
