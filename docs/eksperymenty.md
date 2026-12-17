# Eksperymenty: krok czasowy i rozdzielczość

[← powrót do README](../README.md)

Wyniki poniżej pochodzą z przebiegów testowych na 4 rdzeniach (grudzień 2026). Na Twoim komputerze czasy będą inne, ale proporcje podobne.

## Krok czasowy i CFL

Krok czasowy musi być na tyle krótki, żeby w jednym kroku informacja (wiatr, fale) nie przeskoczyła więcej niż o ok. jedno oczko siatki
(warunek Couranta–Friedrichsa–Lewy'ego). WRF pilnuje prostej reguły: `time_step` ≤ 6 × Δx [km], czyli dla 12 km najwyżej 72 s.

1. Ustaw w `namelist.input`: `time_step = 180`. WRF zatrzyma się od razu:
   ```
   The time step is probably too large for this grid distance, reduce it.
   --- ERROR: Time step too large
   ```
2. Zdejmij bezpiecznik, dopisując w sekcji `&domains`:
   ```
    reasonable_time_step_ratio = 60.,
   ```
   oraz ustaw `run_hours = 6`, `history_interval = 15`. Przy 180 s model liczy się stabilnie (i ok. 2 razy szybciej).
3. Ustaw `time_step = 360`. W `wrf/rsl.error.0000` od 42. minuty prognozy pojawiają się ostrzeżenia:
   ```
   d01 2024-09-14_00:42:00   1  points exceeded v_cfl = 2 in domain d01 ...
   d01 2024-09-14_00:42:00 Max   W:  11  9  9 W:  -0.69  w-cfl:  2.09  dETA:  0.03
   ```
   pionowa liczba Couranta (`w-cfl`) rośnie do ok. 11, a w drugiej godzinie program kończy się błędem `SIGSEGV`.
4. Przy `time_step = 600` awaria następuje już po 30 minutach.

![Pionowa liczba Couranta przy zbyt długim kroku](img/cfl_wrf.png)

Szybkie podejrzenie w terminalu:

```bash
grep -c "points exceeded" wrf/rsl.error.0000
grep "w-cfl" wrf/rsl.error.0000 | tail
```

## Rozdzielczość: domena zagnieżdżona 4 km

W obu plikach namelist ustaw `max_dom = 2`, w `namelist.input` dodatkowo `run_hours = 3`, i uruchom ponownie `skrypty/uruchom_wrf.sh`.
Domena d02 ma 121 × 103 punkty co 4 km wokół Sudetów, krok czasowy 20 s (`parent_time_step_ratio = 3`), bez parametryzacji konwekcji (`cu_physics = -1, 0`).

| Konfiguracja | Czas na 3 h prognozy (4 rdzenie) |
|---|---|
| tylko d01 (12 km) | 2 min 15 s |
| d01 + d02 (12 + 4 km) | 5 min 18 s |

![Opad w domenie 12 km i 4 km](img/nest_opad.png)

Gdyby całą domenę liczyć co 4 km, pracy byłoby ok. 27 razy więcej
(3 razy więcej punktów w każdym kierunku poziomym i 3 razy krótszy krok).
Zagnieżdżenie daje szczegóły tylko tam, gdzie są potrzebne.
