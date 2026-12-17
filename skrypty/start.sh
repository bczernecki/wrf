#!/bin/bash
# =====================================================================
#  Start kontenera z zamontowanym katalogiem repozytorium.
#  Użycie (z dowolnego miejsca):   bash skrypty/start.sh
#  Opcje przez zmienne:
#      GEOG=/sciezka/do/geog  bash skrypty/start.sh   – dane geograficzne
#                                 z innego miejsca na dysku (tylko do odczytu)
#      OBRAZ=mmpa-wrf                                  – nazwa obrazu
# =====================================================================
set -euo pipefail
cd "$(dirname "$0")/.."              # katalog repozytorium
OBRAZ=${OBRAZ:-mmpa-wrf}
ARGS=(--rm -it
      -v "$PWD":/zajecia             # repozytorium = /zajecia w kontenerze
      -u "$(id -u):$(id -g)"         # pliki wynikowe należą do Ciebie, nie do roota
      -e HOME=/tmp
      -w /zajecia)
if [ -n "${GEOG:-}" ]; then
  ARGS+=(-v "$(cd "$GEOG" && pwd)":/zajecia/geog:ro)   # :ro = tylko do odczytu
fi
echo "Katalog $PWD jest widoczny w kontenerze jako /zajecia"
exec docker run "${ARGS[@]}" "$OBRAZ" bash
