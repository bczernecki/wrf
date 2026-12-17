# Montowanie katalogów: jak widzieć pliki z kontenera w swoim systemie

[← powrót do README](../README.md)

Kontener ma własny, odizolowany system plików. Wszystko, co WRF zapisze np. w `/opt` czy `/tmp`,
zniknie razem z kontenerem (a przy `docker run --rm` dzieje się to zaraz po `exit`).
Żeby dane wejściowe i wyniki były dostępne z poziomu systemu operacyjnego, **montujemy katalog z dysku do kontenera**.

## 1. Idea: jeden katalog, dwa widoki

```
 Twój komputer (Linux albo WSL)              kontener mmpa-wrf
 ─────────────────────────────               ─────────────────
 ~/wrf/                          <====>      /zajecia/
 ├── namelist.input                          ├── namelist.input
 ├── geog/WPS_GEOG_LOW_RES/                  ├── geog/WPS_GEOG_LOW_RES/
 ├── gfs_2024091400/                         ├── gfs_2024091400/
 └── wrf/wrfout_d01_...          (wynik)     └── wrf/wrfout_d01_...    (tu zapisuje wrf.exe)
```

To nie jest kopia. Oba widoki pokazują te same pliki na dysku:

- WRF zapisuje `wrfout` w `/zajecia/wrf`, a Ty od razu widzisz go w `~/wrf/wrf` i rysujesz mapy w R.
- Zmieniasz `namelist.input` w ulubionym edytorze na komputerze, a kontener od razu widzi nową wersję.
- Po wyjściu z kontenera pliki zostają na dysku.

## 2. Podstawowe polecenie (Linux i WSL)

Z katalogu repozytorium:

```bash
cd ~/wrf
docker run --rm -it -v "$PWD":/zajecia -w /zajecia mmpa-wrf bash
```

| Fragment | Znaczenie |
|---|---|
| `-v "$PWD":/zajecia` | zamontuj bieżący katalog (`$PWD`) jako `/zajecia` w kontenerze. Format: `-v ŹRÓDŁO_NA_DYSKU:CEL_W_KONTENERZE[:opcje]` |
| `-w /zajecia` | zacznij pracę w tym katalogu |
| `--rm` | usuń kontener po wyjściu (zamontowane pliki zostają) |
| `-it` | tryb interaktywny z terminalem |

Ścieżka źródłowa musi być **bezwzględna** (stąd `$PWD`) i **w cudzysłowie**, jeśli może zawierać spacje.

To samo w dłuższym, bardziej czytelnym zapisie `--mount`:

```bash
docker run --rm -it \
  --mount type=bind,source="$PWD",target=/zajecia \
  mmpa-wrf bash
```

Skrypt `skrypty/start.sh` robi dokładnie to, plus ustawia właściciela plików (punkt 5).

## 3. Windows: WSL 2 i Docker Desktop

Docker Desktop uruchamia kontenery w WSL 2, więc **najlepiej trzymać repozytorium w systemie plików WSL**:

```bash
# terminal Ubuntu (WSL)
cd ~
git clone https://github.com/bczernecki/wrf.git
cd wrf
bash skrypty/start.sh
```

Dostęp do tych plików z Windows:

| Sposób | Jak |
|---|---|
| Eksplorator plików | w terminalu WSL: `explorer.exe .`, albo w pasku adresu: `\\wsl.localhost\Ubuntu\home\<login>\wrf` |
| VS Code | w terminalu WSL: `code .` (rozszerzenie *WSL* otworzy katalog bezpośrednio) |
| RStudio na Windows | otwórz plik przez ścieżkę `\\wsl.localhost\Ubuntu\home\<login>\wrf\...` |

Możesz też zamontować katalog z dysku Windows, ale **będzie to wielokrotnie wolniejsze** (każda operacja na pliku przechodzi przez warstwę tłumaczącą między systemami):

```bash
# z terminala WSL: dysk C: jest widoczny jako /mnt/c
docker run --rm -it -v /mnt/c/Users/<login>/wrf:/zajecia -w /zajecia mmpa-wrf bash
```

```powershell
# z PowerShella
docker run --rm -it -v "${PWD}:/zajecia" -w /zajecia mmpa-wrf bash
docker run --rm -it -v "C:\Users\<login>\wrf:/zajecia" -w /zajecia mmpa-wrf bash
```

Dobry kompromis: model liczy w `~/wrf` w WSL, a gotowe mapy kopiujesz na `C:` (`cp *.png /mnt/c/Users/<login>/Desktop/`).

## 4. Dodatkowe katalogi i tryb tylko do odczytu

Opcję `-v` można podać wiele razy. Przydaje się, gdy dane leżą w innym miejscu niż repozytorium,
np. dane geograficzne na osobnym dysku, wspólne dla kilku projektów:

```bash
docker run --rm -it \
  -v "$PWD":/zajecia \
  -v /dane/WPS_GEOG:/zajecia/geog:ro \
  -v /dane/gfs/2024091400:/zajecia/gfs_2024091400:ro \
  -w /zajecia mmpa-wrf bash
```

- `:ro` (*read-only*) chroni dane przed przypadkowym nadpisaniem. Próba zapisu kończy się błędem
  `Read-only file system`.
- Katalog zamontowany „wewnątrz” innego (`/zajecia/geog` w `/zajecia`) przykrywa to, co tam było.
- Skrót w naszym skrypcie: `GEOG=/dane/WPS_GEOG bash skrypty/start.sh`.

Katalog podany w `GEOG` musi zawierać podkatalog `WPS_GEOG_LOW_RES`, bo tak go szuka `namelist.wps`
(`geog_data_path = '/zajecia/geog/WPS_GEOG_LOW_RES'`). Ścieżki w plikach namelist zawsze podajemy **tak, jak widzi je kontener**.

## 5. Właściciel plików (Linux)

Domyślnie procesy w kontenerze działają jako `root`, więc pliki zapisane w zamontowanym katalogu
należą na Linuksie do roota i nie można ich potem zwykłym użytkownikiem usunąć ani zmienić. Dwa rozwiązania:

```bash
# 1) uruchom kontener jako swój użytkownik (tak robi skrypty/start.sh)
docker run --rm -it -v "$PWD":/zajecia -u "$(id -u):$(id -g)" -e HOME=/tmp -w /zajecia mmpa-wrf bash

# 2) albo napraw właściciela po fakcie
sudo chown -R $USER:$USER ~/wrf/wps ~/wrf/wrf
```

`-e HOME=/tmp` jest potrzebne, bo Twojego użytkownika nie ma w obrazie i nie ma on katalogu domowego.
Na Windows (Docker Desktop) problem właściwie nie występuje.

## 6. Docker Compose: ustawienia w pliku

Zamiast pamiętać opcje, można je zapisać w `docker-compose.yml` (jest w repozytorium):

```yaml
services:
  wrf:
    build: ./docker
    image: mmpa-wrf
    working_dir: /zajecia
    volumes:
      - .:/zajecia
      # - /dane/WPS_GEOG:/zajecia/geog:ro
```

```bash
docker compose build              # budowa obrazu
docker compose run --rm wrf       # powłoka w kontenerze
WRF_UID=$(id -u) WRF_GID=$(id -g) docker compose run --rm wrf   # Linux: pliki należą do Ciebie
```

## 7. Wolumeny Dockera i `docker cp` (dla porządku)

Oprócz montowania katalogu z dysku (*bind mount*) Docker ma **wolumeny**, czyli katalogi zarządzane przez samego Dockera:

```bash
docker volume create wrf-wyniki
docker run --rm -it -v wrf-wyniki:/zajecia/wrf mmpa-wrf bash
```

Są szybkie i wygodne dla baz danych, ale ich zawartości nie widać zwykłym eksploratorem plików
(leżą w `/var/lib/docker/volumes/...` albo wewnątrz maszyny WSL Docker Desktop).
Do zajęć wolimy więc *bind mount*.

Gdy kontener działa bez montowania, pliki można wyciągnąć kopią:

```bash
docker run --name moj-wrf -it mmpa-wrf bash     # bez --rm
# ... praca ...
docker cp moj-wrf:/opt/WRF/run/namelist.input ./namelist_domyslny.input
docker rm moj-wrf
```

## 8. Jak sprawdzić, co jest zamontowane

```bash
# w kontenerze
df -h /zajecia             # z jakiego dysku pochodzi /zajecia
ls -la /zajecia

# na komputerze, gdy kontener działa
docker ps
docker inspect -f '{{range .Mounts}}{{.Type}} {{.Source}} -> {{.Destination}}{{"\n"}}{{end}}' <id_kontenera>
```

## 9. Typowe pułapki

| Objaw | Przyczyna | Rozwiązanie |
|---|---|---|
| W `/zajecia` pusto | montujesz nie ten katalog (np. uruchamiasz `docker run` z innego miejsca) | `cd ~/wrf` przed startem, albo użyj `skrypty/start.sh` |
| `geogrid`: nie znaleziono plików | `geog_data_path` wskazuje ścieżkę z komputera zamiast z kontenera | w namelist zawsze `/zajecia/...` |
| Na komputerze pojawił się pusty katalog należący do roota | Docker tworzy brakujący punkt montowania, np. `geog/` przy `-v .../geog:/zajecia/geog` | nieszkodliwe; usuń `sudo rmdir geog`, jeśli przeszkadza |
| `Permission denied` przy usuwaniu wyników | pliki należą do roota | punkt 5 |
| Bardzo wolno na Windows | pliki na `C:` (`/mnt/c`) | przenieś repozytorium do `~` w WSL |
| `invalid mount config` / `invalid reference format` | spacja w ścieżce bez cudzysłowu | `-v "$PWD":/zajecia` |
| Fedora, RHEL: `Permission denied` mimo poprawnego właściciela | SELinux blokuje dostęp | dopisz `:z` → `-v "$PWD":/zajecia:z` |
