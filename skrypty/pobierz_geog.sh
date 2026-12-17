#!/bin/bash
# =====================================================================
#  Pobranie i rozpakowanie statycznych danych geograficznych WPS
#  (wersja „lowest resolution of each mandatory field”, ok. 150 MB,
#  po rozpakowaniu ok. 1,5 GB) do katalogu geog/.
#  Jeśli adres przestanie działać, pobierz plik ręcznie ze strony:
#  https://www2.mmm.ucar.edu/wrf/users/download/get_sources_wps_geog.html
#  i uruchom:  bash skrypty/pobierz_geog.sh ścieżka/do/geog_low_res_mandatory.tar.gz
# =====================================================================
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p geog
PLIK=${1:-geog/geog_low_res_mandatory.tar.gz}
if [ ! -s "$PLIK" ]; then
  curl -fL --retry 3 -o "$PLIK" \
    https://www2.mmm.ucar.edu/wrf/src/wps_files/geog_low_res_mandatory.tar.gz
fi
tar -xzf "$PLIK" -C geog
ls geog/WPS_GEOG_LOW_RES
du -sh geog/WPS_GEOG_LOW_RES
