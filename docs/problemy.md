# Gdy coś nie działa

[← powrót do README](../README.md)

Najpierw sprawdź, na którym etapie łańcucha skrypt się zatrzymał, i przeczytaj właściwy log:
`wps/geogrid.log`, `wps/ungrib.log`, `wps/metgrid.log`, `wrf/rsl.error.0000`.

| Objaw | Przyczyna i rozwiązanie |
|---|---|
| `docker: permission denied ... docker.sock` | Linux: użytkownik nie jest w grupie `docker` (`sudo usermod -aG docker $USER`, potem ponowne zalogowanie) |
| `docker build` przerywa się na kompilacji WRF | za mało pamięci; zwiększ RAM dla WSL (`.wslconfig`) albo zmniejsz `-j 4` w Dockerfile |
| `Brak .../geog/WPS_GEOG_LOW_RES` | nie rozpakowano danych geograficznych (README, krok 3) albo zamontowano zły katalog |
| geogrid: `Could not open .../index` | zła `geog_data_path` w `namelist.wps`; podaj ścieżkę widzianą z kontenera |
| ungrib: brak plików `FILE:*` | brak danych GFS albo daty w `namelist.wps` nie pasują do pobranych plików |
| real: `num_metgrid_levels` | wpisz w `namelist.input` liczbę z `ncdump -h wps/met_em.d01.*.nc \| grep num_metgrid_levels` (dla naszego skryptu GFS: 34) |
| wrf: `Time step too large` | `time_step` ≤ 6 × Δx [km] (zob. [eksperymenty](eksperymenty.md)) |
| wrf: `points exceeded cfl`, potem `SIGSEGV` | niestabilność numeryczna; skróć krok czasowy |
| `Killed` w trakcie wrf.exe | brak pamięci; mniej procesów (`NP=2`) albo więcej RAM dla Dockera |
| Bardzo wolno na Windows | pliki na `C:` (`/mnt/c`); przenieś repozytorium do `~` w WSL |
| Nie mogę usunąć `wps/`, `wrf/` | pliki należą do roota; [montowanie, punkt 5](montowanie.md#5-właściciel-plików-linux) |
| Ponowne uruchomienie miesza stare pliki | `uruchom_wrf.sh` czyści `wps/` i pliki wejściowe w `wrf/`; stare `wrfout_*` usuń ręcznie |
