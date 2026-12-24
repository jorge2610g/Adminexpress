#!/usr/bin/env bash
# Maqueta (izquierda) y panel (derecha) lado a lado, con datos inventados. No toca el servidor.
# uso: tool/comprobar/comparar.sh <carpeta de salida>   (antes: tool/comprobar/build.sh)
# Solo algunos módulos: SOLO="R9 R13" tool/comprobar/comparar.sh <salida>
# Deja en <salida>/pares: a* computadora, b* pestañas de dentro, t* teléfono. En <salida>/maqueta/m_<código>.png
# quedan también las fichas y ventanas de la maqueta (ventanas.txt); esas se abren a mano en el panel con run.js.
set -eu
D=$(cd "$(dirname "$0")" && pwd); O=$(mkdir -p "$1" && cd "$1" && pwd); H="$D/../../docs/maquetas/flujo-panel/proyecto/index.html"; A=1300
export NODE_PATH="${NODE_PATH:-$(npm root -g)}" D
mkdir -p "$O"/{panel,panel_tel,pares}
L="$O/listas"; mkdir -p "$L"; for f in modulos pestanas ventanas; do grep -E "^(${SOLO:+$(tr ' ' '|' <<<"$SOLO")})${SOLO:+(_|\\||$)}" "$D/$f.txt" > "$L/$f.txt" || true; done
panel(){ # <destino> <ancho> ; por la entrada: "R3_1|Pedidos y viajes|Resumen"
 export S=$1 W=$2 A; xargs -P 6 -d '\n' -I{} bash -c 'IFS="|" read -r r n t <<< "$1"; T=()
  [ "$W" -lt 700 ] && [ "$n" != Inicio ] && T=("@351,$((A-30))" "~900"); T+=("$n"); [ -n "$t" ] && T+=("$t")
  timeout 80 node "$D/run.js" "$S/$r" "$W" "$A" super "Elegir ciudad" Iquique Listo "${T[@]}" >"$S/$r.log" 2>&1 || echo "FALLÓ $r"' _ {}; }
cods(){ cut -d'|' -f1 "$@"; }
node "$D/maqueta.js" "$H" "$O/maqueta" Computadora $A $(cods "$L/modulos.txt" "$L/pestanas.txt" "$L/ventanas.txt") & M=$!
node "$D/maqueta.js" "$H" "$O/maqueta_tel" Teléfono $A $(cods "$L/modulos.txt" "$L/ventanas.txt") & N=$!
cat "$L/modulos.txt" "$L/pestanas.txt" | panel "$O/panel" 1280
panel "$O/panel_tel" 390 < "$L/modulos.txt"
wait $M $N
grep -HE 'NO ESTÁ|PAGEERR' "$O"/panel*/*.log || echo 'Sin errores de página'
junta(){ # <letra> <por imagen> <columnas> <arriba> <izquierda> <maqueta> <panel> códigos...
 local l=$1 k=$2 c=$3 y=$4 x=$5 m=$6 p=$7 i=0; shift 7
 while [ $# -gt 0 ]; do local L=(); while [ $# -gt 0 ] && [ ${#L[@]} -lt "$k" ]; do L+=("$O/$m/m_$1.png=$O/$p/$1.png"); shift; done
  python3 -I "$D/pares.py" "$O/pares/$l$i.png" "$c" "$y" "$x" "${L[@]}"; i=$((i+1)); done; }
junta a 4 2 0 220 maqueta panel $(cods "$L/modulos.txt")
junta b 6 2 60 220 maqueta panel $(cods "$L/pestanas.txt")
junta t 3 3 0 0 maqueta_tel panel_tel $(cods "$L/modulos.txt")
ls "$O/pares"
