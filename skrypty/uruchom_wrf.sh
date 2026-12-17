#!/bin/bash
# =====================================================================
#  Cały łańcuch WRF wewnątrz kontenera:
#  WPS (geogrid → ungrib → metgrid) → real.exe → wrf.exe
#
#  Uruchamiać w kontenerze, w katalogu /zajecia (= katalog repozytorium):
#      bash skrypty/uruchom_wrf.sh
#  Zmienne (opcjonalne):
#      NP=4                       liczba procesów MPI dla real i wrf
#      GFS=/zajecia/gfs_2024091400  katalog z plikami GRIB2 z GFS
# =====================================================================
set -euo pipefail
NP=${NP:-4}
Z=/zajecia
GFS=${GFS:-$Z/gfs_2024091400}

[ -d "$Z/geog/WPS_GEOG_LOW_RES" ] || { echo "Brak $Z/geog/WPS_GEOG_LOW_RES – patrz README, krok 3"; exit 1; }
ls "$GFS"/gfs.t*z.pgrb2.0p50.f* > /dev/null 2>&1 || { echo "Brak plików GFS w $GFS – patrz README, krok 4"; exit 1; }
mkdir -p $Z/wps $Z/wrf

echo "== 1/5 geogrid: siatka modelu i dane statyczne (rzeźba, użytkowanie terenu, gleby)"
cd $Z/wps
rm -f geo_em.* FILE:* met_em.* GRIBFILE.* *.log
cp $Z/namelist.wps .
ln -sfn /opt/WPS/geogrid .          # katalog z GEOGRID.TBL
mpirun -np 1 /opt/WPS/geogrid.exe > geogrid.out 2>&1 || { tail geogrid.log; exit 1; }
ls geo_em.d0*.nc

echo "== 2/5 ungrib: rozpakowanie GRIB2 z GFS do formatu pośredniego"
ln -sf /opt/WPS/ungrib/Variable_Tables/Vtable.GFS Vtable
/opt/WPS/link_grib.csh "$GFS"/gfs.t*z.pgrb2.0p50.f*
/opt/WPS/ungrib.exe > ungrib.out 2>&1 || { tail ungrib.log; exit 1; }
ls FILE:* | head -3

echo "== 3/5 metgrid: interpolacja GFS na siatkę modelu"
ln -sfn /opt/WPS/metgrid .
mpirun -np 1 /opt/WPS/metgrid.exe > metgrid.out 2>&1 || { tail metgrid.log; exit 1; }
ls met_em.d0* | head -3
rm -f FILE:*                        # pliki pośrednie (ok. 180 MB każdy) nie są już potrzebne

echo "== 4/5 real: warunki początkowe i brzegowe"
cd $Z/wrf
rm -f rsl.* met_em.* wrfinput_* wrfbdy_*
for f in /opt/WRF/run/*; do b=$(basename "$f"); [ "$b" = namelist.input ] || ln -sf "$f" .; done
cp $Z/namelist.input .
ln -sf $Z/wps/met_em.d0* .
mpirun -np $NP ./real.exe
tail -1 rsl.error.0000
ls wrfinput_d0* wrfbdy_d01

echo "== 5/5 wrf: prognoza (to trwa najdłużej; postęp: tail -f wrf/rsl.error.0000)"
time mpirun -np $NP ./wrf.exe
tail -1 rsl.error.0000
ls -lh wrfout_d0*
