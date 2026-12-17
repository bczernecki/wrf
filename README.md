# WRF w Dockerze: prognoza burzy Borys krok po kroku

Materiały do zajęć *Matematyczne modelowanie procesów meteorologicznych i klimatycznych* (UAM, Zakład Klimatologii).
Uruchomimy model **WRF 4.7.1** z systemem **WPS 4.6.0** na własnym komputerze, w kontenerze Dockera.
Przypadek: **burza (niż) Borys**, start 14.09.2024 00 UTC, prognoza na 24 h, domena 100 × 90 punktów co 12 km nad Polską i Czechami.
Dane początkowe i brzegowe: **GFS 0,5°** z publicznego archiwum NOAA na AWS (bez rejestracji).
Wyniki rysujemy w **R** i w **Pythonie**.

![Opad dobowy z WRF](docs/img/wrf_opad_24h_R.png)

Instrukcja działa na **Windows 10/11 (Docker Desktop + WSL 2)** i na **Linuksie** (x86_64).
Komputery Mac nie są wspierane: na procesorach Apple obraz x86_64 działa tylko w emulacji i liczy się bardzo wolno.

## Spis treści

0. [Czego potrzebujesz](#0-czego-potrzebujesz)
1. [Instalacja Dockera](#1-instalacja-dockera)
2. [Pobranie repozytorium i budowa obrazu](#2-pobranie-repozytorium-i-budowa-obrazu)
3. [Dane geograficzne](#3-dane-geograficzne-jednorazowo)
4. [Dane GFS](#4-dane-gfs-dla-przypadku-borysa)
5. [Start kontenera i montowanie katalogów](#5-start-kontenera-i-montowanie-katalogów)
6. [Uruchomienie modelu](#6-uruchomienie-modelu)
7. [Mapy wyników w R i w Pythonie](#7-mapy-wyników-w-r-i-w-pythonie)
8. [Ćwiczenia](#8-ćwiczenia)

Osobne opracowania: [montowanie katalogów](docs/montowanie.md), [eksperymenty z krokiem czasowym i rozdzielczością](docs/eksperymenty.md), [gdy coś nie działa](docs/problemy.md).

## Zawartość repozytorium

```
wrf/
├── README.md                 ta instrukcja
├── docker/Dockerfile         przepis na obraz: Ubuntu 24.04 + NetCDF + MPI + JasPer + WRF + WPS
├── docker-compose.yml        alternatywny sposób startu kontenera
├── namelist.wps              ustawienia WPS (domena, odwzorowanie, dane geograficzne)
├── namelist.input            ustawienia WRF (czas, krok, fizyka)
├── skrypty/
│   ├── start.sh              start kontenera z zamontowanym repozytorium
│   ├── pobierz_geog.sh       dane geograficzne WPS (raz)
│   ├── pobierz_gfs.sh        wybrane pola GFS z archiwum NOAA na AWS
│   └── uruchom_wrf.sh        cały łańcuch: geogrid → ungrib → metgrid → real → wrf
├── wizualizacja/
│   ├── mapy_wrf.R            mapy w R (ncdf4 + terra)
│   ├── mapy_wrf.py           te same mapy w Pythonie (wrf-python + cartopy)
│   ├── instaluj_pakiety.R    pakiety R
│   └── environment.yml       środowisko conda/mamba dla Pythona
└── docs/                     montowanie, eksperymenty, rozwiązywanie problemów
```

Katalogi z danymi i wynikami (`geog/`, `gfs_*/`, `wps/`, `wrf/`) powstają w trakcie pracy i są w `.gitignore`.

## 0. Czego potrzebujesz

| Zasób | Ilość |
|---|---|
| System | Windows 10/11 z WSL 2 albo Linux x86_64 |
| Dysk | ok. 12 GB (obraz 2,7 GB, dane geograficzne 1,5 GB, GFS 0,4 GB, pliki pośrednie WPS do 1,8 GB, wyniki ok. 1 GB) |
| Pamięć RAM | min. 8 GB (dla Dockera co najmniej 4 GB) |
| Rdzenie | 4 lub więcej |
| Czas | budowa obrazu 30–60 min (raz), WPS ok. 1 min, prognoza 24 h ok. 11 min na 4 rdzeniach |

## 1. Instalacja Dockera

### Windows 10/11

1. Zainstaluj [Docker Desktop](https://www.docker.com/products/docker-desktop/) i przy instalacji zostaw zaznaczone **Use WSL 2**.
2. Jeśli nie masz jeszcze Ubuntu w WSL, w PowerShellu (jako administrator): `wsl --install -d Ubuntu`, potem restart.
3. W Docker Desktop: *Settings → Resources → WSL integration* → włącz integrację z Ubuntu.
4. **Wszystkie dalsze polecenia wpisuj w terminalu Ubuntu (WSL)**, nie w PowerShellu.
5. Pamięć dla WSL ustawisz w pliku `%UserProfile%\.wslconfig`:
   ```ini
   [wsl2]
   memory=8GB
   processors=4
   ```
   i potem `wsl --shutdown` w PowerShellu.

### Linux (Ubuntu, Debian)

```bash
sudo apt install docker.io docker-compose-v2 git
sudo usermod -aG docker $USER      # potem wyloguj się i zaloguj ponownie
```

### Sprawdzenie

```bash
docker run --rm hello-world
```

## 2. Pobranie repozytorium i budowa obrazu

```bash
cd ~
git clone https://github.com/bczernecki/wrf.git
cd wrf
docker build -t mmpa-wrf docker/
```

Na Windows trzymaj repozytorium w katalogu domowym WSL (`~/wrf`), a nie na dysku `C:` (`/mnt/c/...`): dostęp do plików Windows z kontenera jest wielokrotnie wolniejszy.

Budowa trwa 30–60 minut (najdłużej kompiluje się WRF). Przerwaną budowę wznowisz tym samym poleceniem: Docker zaczyna od ostatniego gotowego kroku.
Sprawdzenie:

```bash
docker run --rm mmpa-wrf ls /opt/WRF/main /opt/WPS
# powinny być: real.exe, wrf.exe oraz geogrid.exe, ungrib.exe, metgrid.exe
```

<details>
<summary>Co jest w obrazie i dlaczego tak</summary>

- Ubuntu 24.04, gfortran, OpenMPI, NetCDF z repozytorium Ubuntu.
- WRF szuka bibliotek NetCDF w `$NETCDF/lib`, a Ubuntu trzyma je w `/usr/lib/x86_64-linux-gnu`, więc obraz tworzy katalog `/opt/netcdf` z dowiązaniami.
- **JasPer 2.0.33** kompilowany ze źródeł: Ubuntu 24.04 nie ma już pakietu `libjasper-dev`, a WPS 4.6 używa funkcji `jpc_decode`, której nie ma w JasPer 3 i 4.
- WRF: `./configure` opcja 34 (gfortran + MPI, dmpar) i 1 (zagnieżdżanie domen), `./compile em_real`.
- WPS: opcja 3 (gfortran, dmpar).
- Wersje są przypięte (v4.7.1, v4.6.0), więc obraz zbuduje się tak samo za rok.
</details>

## 3. Dane geograficzne (jednorazowo)

WPS potrzebuje statycznych danych o rzeźbie, użytkowaniu terenu, glebach i albedo.
Używamy najlżejszego zestawu (*lowest resolution of each mandatory field*, ok. 150 MB, po rozpakowaniu 1,5 GB).

```bash
bash skrypty/pobierz_geog.sh
```

Jeśli pobieranie nie zadziała, ściągnij plik `geog_low_res_mandatory.tar.gz` w przeglądarce ze strony
[WPS V4 Geographical Static Data](https://www2.mmm.ucar.edu/wrf/users/download/get_sources_wps_geog.html)
i rozpakuj go skryptem:

```bash
bash skrypty/pobierz_geog.sh ~/Pobrane/geog_low_res_mandatory.tar.gz
# na Windows plik z Pobranych: /mnt/c/Users/<login>/Downloads/geog_low_res_mandatory.tar.gz
```

Efekt: katalog `geog/WPS_GEOG_LOW_RES/` (albedo_modis, topo_gmted2010_5m, ...).
Jeśli dane geograficzne masz już gdzie indziej, nie musisz ich kopiować: zobacz [montowanie dodatkowych katalogów](docs/montowanie.md#4-dodatkowe-katalogi-i-tryb-tylko-do-odczytu).

## 4. Dane GFS dla przypadku Borysa

```bash
bash skrypty/pobierz_gfs.sh 20240914 00 24 3
#                           data     cykl długość [h] co ile [h]
```

Skrypt czyta plik indeksu `.idx` każdego terminu i pobiera tylko pola potrzebne WPS (zakresy bajtów HTTP), ok. 45 MB zamiast ok. 150 MB na termin.
Wynik: 9 plików w `gfs_2024091400/` (ok. 410 MB, kilka minut).
Archiwum na AWS sięga 2021 roku, więc tym samym skryptem pobierzesz dane dla innych sytuacji (pamiętaj wtedy o datach w obu plikach namelist).

## 5. Start kontenera i montowanie katalogów

Kontener ma własny system plików, który znika po wyjściu (`--rm`).
Żeby dane wejściowe i wyniki były wspólne dla kontenera i Twojego systemu, **montujemy katalog repozytorium jako `/zajecia`**:

```bash
bash skrypty/start.sh
```

co jest skrótem dla:

```bash
# -v  katalog repozytorium  <->  /zajecia w kontenerze
# -u  pliki wynikowe należą do Ciebie, nie do roota
docker run --rm -it \
  -v "$PWD":/zajecia \
  -u "$(id -u):$(id -g)" \
  -e HOME=/tmp -w /zajecia \
  mmpa-wrf bash
```

| Na Twoim komputerze | W kontenerze |
|---|---|
| `~/wrf/namelist.input` | `/zajecia/namelist.input` |
| `~/wrf/geog/WPS_GEOG_LOW_RES/` | `/zajecia/geog/WPS_GEOG_LOW_RES/` |
| `~/wrf/wrf/wrfout_d01_...` | `/zajecia/wrf/wrfout_d01_...` |

To ten sam katalog widziany z dwóch stron: plik zapisany przez WRF w `/zajecia/wrf` od razu widać w `~/wrf/wrf`,
a zmianę w `namelist.input` zrobioną w edytorze na komputerze od razu widzi kontener.
Na Windows otworzysz go w Eksploratorze poleceniem `explorer.exe .` w terminalu WSL
(albo pod adresem `\\wsl.localhost\Ubuntu\home\<login>\wrf`).

Alternatywnie przez Docker Compose: `docker compose run --rm wrf`.
Szczegóły, dodatkowe katalogi, tryb tylko do odczytu, wolumeny i typowe pułapki: **[docs/montowanie.md](docs/montowanie.md)**.

## 6. Uruchomienie modelu

W kontenerze:

```bash
NP=4 bash skrypty/uruchom_wrf.sh
```

`NP` to liczba procesów MPI (najlepiej liczba rdzeni). Skrypt wykonuje kolejno:

| Krok | Program | Co robi | Wynik |
|---|---|---|---|
| 1 | `geogrid.exe` | siatka modelu i dane statyczne | `wps/geo_em.d01.nc` |
| 2 | `ungrib.exe` | rozpakowanie GRIB2 według `Vtable.GFS` | `wps/FILE:2024-09-14_00`, ... |
| 3 | `metgrid.exe` | interpolacja GFS na siatkę modelu | `wps/met_em.d01.*.nc` |
| 4 | `real.exe` | warunki początkowe i brzegowe | `wrf/wrfinput_d01`, `wrf/wrfbdy_d01` |
| 5 | `wrf.exe` | prognoza | `wrf/wrfout_d01_2024-09-14_00:00:00` |

Postęp obserwujesz w drugim terminalu (na komputerze, nie w kontenerze, bo katalog jest wspólny):

```bash
tail -f ~/wrf/wrf/rsl.error.0000
# Timing for main: time 2024-09-14_00:02:00 on domain   1:    0.20579 elapsed seconds
```

Każda linia to jeden krok czasowy (60 s czasu modelu). Koniec: `wrf: SUCCESS COMPLETE WRF`.
Plik `wrfout` (NetCDF, 25 terminów co godzinę) ma ok. 930 MB.

Najważniejsze ustawienia:

| Plik | Parametr | Wartość | Znaczenie |
|---|---|---|---|
| namelist.wps | `e_we`, `e_sn`, `dx` | 100, 90, 12000 | rozmiar domeny i krok siatki [m] |
| namelist.wps | `ref_lat`, `ref_lon` | 51, 17 | środek domeny, odwzorowanie Lamberta |
| namelist.input | `run_hours` | 24 | długość prognozy |
| namelist.input | `time_step` | 60 | krok czasowy [s], najwyżej 6 × Δx w km |
| namelist.input | `e_vert`, `p_top_requested` | 40, 5000 | poziomy pionowe, górna granica [Pa] |
| namelist.input | `physics_suite` | 'CONUS' | Thompson, RRTMG, MYJ, Tiedtke, Noah |
| namelist.input | `num_metgrid_levels` | 34 | musi się zgadzać z plikami met_em |

## 7. Mapy wyników w R i w Pythonie

Mapy rysujemy już poza kontenerem, na swoim komputerze (w WSL albo w Linuksie), bo wynik leży w zamontowanym katalogu.

**R** (pakiety `ncdf4`, `terra`, `maps`):

```bash
Rscript wizualizacja/instaluj_pakiety.R          # raz
Rscript wizualizacja/mapy_wrf.R wrf/wrfout_d01_2024-09-14_00:00:00
```

**Python** ([mamba](https://github.com/conda-forge/miniforge) lub conda):

```bash
mamba env create -f wizualizacja/environment.yml  # raz
mamba activate wrfpy
python wizualizacja/mapy_wrf.py wrf/wrfout_d01_2024-09-14_00:00:00
```

Powstają: `wrf_opad_24h_R.png`, `wrf_t2_wiatr_R.png`, `wrf_opad_klodzko_R.png` oraz `wrf_opad_24h_py.png`, `wrf_t2_wiatr_py.png`.

| R: ncdf4 + terra | Python: wrf-python + cartopy |
|---|---|
| ![](docs/img/wrf_opad_24h_R.png) | ![](docs/img/wrf_opad_24h_py.png) |

Kolor to suma opadu RAINNC + RAINC [mm] od 14.09 00 UTC do 15.09 00 UTC.
W naszym przebiegu maksimum w domenie to 175 mm na pogórzu Beskidów, w Jesionikach do 134 mm, w oczku najbliższym Kłodzka 40 mm.

Różnice podejść: R daje pełną kontrolę, ale odwzorowanie i obrót wiatru do kierunków geograficznych trzeba zrobić samemu.
`wrf-python` zna konwencje WRF (np. `getvar(nc, "uvmet10")` obraca wiatr, `get_cartopy()` odczytuje odwzorowanie).

## 8. Ćwiczenia

1. **Fizyka.** Zmień `mp_physics` (np. na 6, WSM6) w `namelist.input` i porównaj opad w Kłodzku oraz maksimum w domenie.
2. **Krok czasowy.** Ustaw `time_step = 180`. Dlaczego WRF odmawia startu? Potem przeprowadź eksperyment z [docs/eksperymenty.md](docs/eksperymenty.md#krok-czasowy-i-cfl).
3. **Rozdzielczość.** Włącz domenę zagnieżdżoną 4 km (`max_dom = 2` w obu plikach namelist), ustaw `run_hours = 3` i porównaj czas obliczeń.
4. **Obserwacje.** Pobierz dobowe sumy opadu IMGW pakietem R [`climate`](https://github.com/bczernecki/climate)
   (`meteo_imgw(interval = "daily", rank = "precip", year = 2024)`) i porównaj z modelem.
   Uwaga: doba opadowa IMGW trwa od 06 do 06 UTC, więc przedłuż prognozę do 30 h.

## Literatura

- Skamarock W.C. i in. (2019) *A Description of the Advanced Research WRF Model Version 4*. NCAR/TN-556+STR.
- Powers J.G. i in. (2017) The Weather Research and Forecasting Model: overview, system efforts, and future directions. *BAMS* 98.
- [WRF Users' Guide](https://www2.mmm.ucar.edu/wrf/users/wrf_users_guide/build/html/index.html)
