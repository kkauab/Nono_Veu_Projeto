#!/usr/bin/env bash
# Todos os atlas de uma ou mais skins, 4 por vez (TAREFAS=N muda). Na raiz do projeto:
#   PYTHON_BPY=python bash tools/blender/senu_3d2d_v1/skins.sh chacal eco
# PYTHON_BPY é um Python com o módulo bpy. SO="comum mar" refaz só esses atlas.
PY=${PYTHON_BPY:-python}; N=${TAREFAS:-4}; AQUI=$(dirname "$0"); mkdir -p tmp/skins
export SENU_NUCLEOS=${SENU_NUCLEOS:-1} OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
declare -A OP=([espada]="--golpes" [adagas]="--golpes --conjunto adagas" [lanca]="--golpes --lanca" [comum]="--conjunto comum"
  [lanca_comum]="--conjunto lanca_comum" [mar]="--conjunto mar" [totem_comum]="--conjunto totem_comum" [totem_adagas]="--conjunto totem_adagas"
  [totem_lanca]="--conjunto totem_lanca" [passos_comum]="--passos comum" [passos_adagas]="--passos adagas" [passos_lanca]="--passos lanca" [remo]="--remo")
for s in "$@"; do for k in ${SO:-espada comum mar remo passos_comum totem_comum adagas passos_adagas totem_adagas lanca lanca_comum passos_lanca totem_lanca}; do
  ("$PY" "$AQUI/render_senu_3d2d.py" -- --skin "$s" --rapido --paleta v2 --figurino capa4 ${OP[$k]} > "tmp/skins/${s}_$k.log" 2>&1 \
    && echo "ok $s $k" || echo "FALHOU $s $k (tmp/skins/${s}_$k.log)") &
  while [ "$(jobs -rp | wc -l)" -ge "$N" ]; do wait -n; done
done; done; wait
