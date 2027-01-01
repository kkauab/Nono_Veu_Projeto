# Personagens da Casa da Vida

Escriba sem rosto, Estátua do vigia, Guardião dos selos e Arquivista, em 3D+2D: 8 direções, 24 ticks por segundo, pés no pivô.

- `figurino_*.py`: o corpo e a roupa de cada um. `clips_*.py`: as poses e os instantes de cada golpe. `render_casa.py`: renderiza e monta a folha.
- Ver uma pose: `python render_casa.py -- --quem vigia --ver walk:3:1 --saida v.png --zoom 4` (clipe:quadro:direção; 0 é a direita, 2 é de frente).
- Renderizar por partes: `--quem vigia --render walk:0-3,attack:0-7 --cache PASTA`. São cerca de 640 quadros por personagem; quatro processos juntos levam de 8 a 15 minutos.
- Montar a folha: `--quem vigia --montar --cache PASTA`. Sai em `assets/sprites/casa_vida_personagens_v1/`. Depois rode o Godot com `--import`.
- Se um tempo mudar aqui, mude também em `scripts/actors/enemy_tempo.gd` ou `archivist.gd`: os testes `life_house_scribe_test`, `life_house_guards_test` e `archivist_test` comparam.
- Precisa do módulo `bpy` do Blender no Python.
