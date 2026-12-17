#!/bin/bash
# =====================================================================
#  Pobieranie prognozy GFS 0,5° z archiwum NOAA w chmurze AWS
#  Ściągamy tylko pola potrzebne WPS (ungrib, Vtable.GFS) – zamiast
#  ok. 150 MB na plik wychodzi ok. 40 MB. Bez rejestracji i kluczy.
#
#  Użycie:  ./pobierz_gfs.sh 20240914 00 24 3
#           (data, cykl, długość prognozy w h, co ile godzin)
# =====================================================================
set -euo pipefail
DATA=${1:-20240914}; CYKL=${2:-00}; DLUGOSC=${3:-24}; CO=${4:-3}
URL=https://noaa-gfs-bdp-pds.s3.amazonaws.com/gfs.${DATA}/${CYKL}/atmos
KAT=${KAT_GFS:-gfs_${DATA}${CYKL}}
mkdir -p "$KAT"

# pola z Vtable.GFS: na poziomach ciśnienia + przy powierzchni i w glebie
WZOR=':(HGT|TMP|RH|UGRD|VGRD):[0-9.]+ mb:|:(PRES|HGT|TMP|WEASD|SNOD|LAND|ICEC|TSOIL|SOILW):surface:|:(PRMSL|MSLET):mean sea level:|:(TMP|RH|SPFH):2 m above ground:|:(UGRD|VGRD):10 m above ground:|:(TSOIL|SOILW):[0-9.]+-[0-9.]+ m below ground:'

for h in $(seq 0 "$CO" "$DLUGOSC"); do
  f=$(printf "gfs.t%sz.pgrb2.0p50.f%03d" "$CYKL" "$h")
  [ -s "$KAT/$f" ] && { echo "jest już $f"; continue; }
  echo "pobieram $f"
  curl -sf "$URL/$f.idx" -o "$KAT/$f.idx"
  # zakresy bajtów wybranych rekordów (sąsiednie łączymy w jeden)
  awk -F: -v wzor="$WZOR" '
    { start[NR]=$2; line[NR]=$0 } END {
      for (i=1;i<=NR;i++) if (line[i] ~ wzor) {
        s=start[i]; e=(i<NR)? start[i+1]-1 : "";
        if (have && s==pe+1) { pe=e } else { if (have) print ps"-"pe; ps=s; pe=e; have=1 }
      }
      if (have) print ps"-"pe }' "$KAT/$f.idx" > "$KAT/$f.zakresy"
  : > "$KAT/$f.tmp"
  while read -r r; do curl -sf -r "$r" "$URL/$f" >> "$KAT/$f.tmp"; done < "$KAT/$f.zakresy"
  mv "$KAT/$f.tmp" "$KAT/$f"; rm -f "$KAT/$f.idx" "$KAT/$f.zakresy"
done
du -sh "$KAT"
