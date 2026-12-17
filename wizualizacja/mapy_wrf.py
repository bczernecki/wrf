# =====================================================================
#  Wykład 4 – te same mapy WRF w Pythonie: wrf-python + cartopy
#  Środowisko (raz):  conda create -n wrf -c conda-forge python=3.12 \
#                         wrf-python cartopy xarray netcdf4 matplotlib
#  Użycie: python mapy_wrf.py ścieżka/do/wrfout_d01_...  (bez argumentu: pierwszy
#  plik wrfout_d01_* w bieżącym katalogu). Rysunki trafiają do bieżącego katalogu.
# =====================================================================
import glob
import sys
import numpy as np
import matplotlib.pyplot as plt
import cartopy.crs as ccrs
import cartopy.feature as cfeature
from netCDF4 import Dataset
from wrf import getvar, ALL_TIMES, get_cartopy, latlon_coords, to_np, extract_times

plik = sys.argv[1] if len(sys.argv) > 1 else sorted(glob.glob("wrfout_d01_*"))[0]
nc = Dataset(plik)
czasy = extract_times(nc, ALL_TIMES)


def dzien(t):                                  # numpy datetime64 -> "14.09 00"
    t = np.datetime_as_string(t, unit="h")
    return f"{t[8:10]}.{t[5:7]} {t[11:13]}"

# --- 1) opad za całą symulację: wrf-python zna odwzorowanie z pliku -------
rainnc = getvar(nc, "RAINNC", timeidx=ALL_TIMES)
rainc = getvar(nc, "RAINC", timeidx=ALL_TIMES)
opad = (rainnc + rainc)
opad24 = opad[-1] - opad[0]
lats, lons = latlon_coords(opad24)
proj = get_cartopy(opad24)                     # Lambert z atrybutów WRF
print(f"Maksimum opadu: {float(opad24.max()):.0f} mm")

progi = [0, 1, 5, 10, 20, 40, 60, 80, 100, 150, 200, 300]
fig = plt.figure(figsize=(8, 7))
ax = plt.axes(projection=proj)
cf = ax.contourf(to_np(lons), to_np(lats), to_np(opad24), levels=progi,
                 cmap="YlGnBu", transform=ccrs.PlateCarree())
ax.add_feature(cfeature.BORDERS, linewidth=0.6)
ax.add_feature(cfeature.COASTLINE, linewidth=0.6)
ax.gridlines(draw_labels=True, linewidth=0.3, x_inline=False, y_inline=False)
plt.colorbar(cf, ax=ax, shrink=0.8, label="opad [mm]", spacing="uniform", ticks=progi)
ax.set_title(f"WRF 12 km: opad {dzien(czasy[0])} – {dzien(czasy[-1])} UTC [mm]")
plt.savefig("wrf_opad_24h_py.png", dpi=150, bbox_inches="tight")
plt.close()

# --- 2) temperatura 2 m i wiatr 10 m (obrócony do kierunków geograficznych) ---
k = 12
t2 = getvar(nc, "T2", timeidx=k) - 273.15
uv = getvar(nc, "uvmet10", timeidx=k)          # u, v względem Ziemi, nie siatki
fig = plt.figure(figsize=(8, 7))
ax = plt.axes(projection=proj)
cf = ax.contourf(to_np(lons), to_np(lats), to_np(t2), levels=np.arange(-8, 30, 2), cmap="RdYlBu_r", extend="both",
                 transform=ccrs.PlateCarree())
s = slice(2, None, 6)
ax.quiver(to_np(lons)[s, s], to_np(lats)[s, s], to_np(uv[0])[s, s], to_np(uv[1])[s, s],
          transform=ccrs.PlateCarree(), scale=300, width=0.002)
ax.add_feature(cfeature.BORDERS, linewidth=0.6)
ax.add_feature(cfeature.COASTLINE, linewidth=0.6)
plt.colorbar(cf, ax=ax, shrink=0.8, label="T2 [°C]")
ax.set_title(f"WRF: temperatura 2 m [°C] i wiatr 10 m, {dzien(czasy[k])} UTC")
plt.savefig("wrf_t2_wiatr_py.png", dpi=150, bbox_inches="tight")
plt.close()
print("Zapisano: wrf_opad_24h_py.png, wrf_t2_wiatr_py.png")
