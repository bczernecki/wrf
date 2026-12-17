# =====================================================================
#  Wykład 4 – wyniki WRF w R: opad dobowy, temperatura i wiatr, przebieg
#  w punkcie. Pakiety: ncdf4, terra, maps (install.packages(...)).
#  Użycie: Rscript mapy_wrf.R ścieżka/do/wrfout_d01_...  (bez argumentu: pierwszy
#  plik wrfout_d01_* w bieżącym katalogu). Rysunki trafiają do bieżącego katalogu.
# =====================================================================
library(ncdf4)
library(terra)

arg  <- commandArgs(trailingOnly = TRUE)
plik <- if (length(arg)) arg[1] else list.files(".", pattern = "^wrfout_d01_", full.names = TRUE)[1]
nc   <- nc_open(plik)

# --- współrzędne i czas -------------------------------------------
lat  <- ncvar_get(nc, "XLAT")[, , 1]           # macierz [x, y]
lon  <- ncvar_get(nc, "XLONG")[, , 1]
czas <- as.POSIXct(ncvar_get(nc, "Times"), format = "%Y-%m-%d_%H:%M:%S", tz = "UTC")
cat("Plik:", plik, "| siatka", dim(lat)[1], "x", dim(lat)[2], "| terminy:", length(czas), "\n")

# --- siatka WRF jako raster w odwzorowaniu Lamberta ------------------
# WRF liczy na płaszczyźnie odwzorowania, więc raster w metrach jest dokładny
dx   <- ncatt_get(nc, 0, "DX")$value
lcc  <- sprintf("+proj=lcc +lat_1=%g +lat_2=%g +lat_0=%g +lon_0=%g +R=6370000 +units=m",
                ncatt_get(nc, 0, "TRUELAT1")$value, ncatt_get(nc, 0, "TRUELAT2")$value,
                ncatt_get(nc, 0, "MOAD_CEN_LAT")$value, ncatt_get(nc, 0, "STAND_LON")$value)
xy0  <- project(cbind(lon[1, 1], lat[1, 1]), from = "EPSG:4326", to = lcc)  # środek oczka (1,1)
nx <- dim(lat)[1]; ny <- dim(lat)[2]
do_rastra <- function(m) {        # m[x, y] (y od południa) -> raster (wiersze od północy)
  r <- rast(t(m[, ny:1]), crs = lcc,
            extent = ext(xy0[1] - dx / 2, xy0[1] - dx / 2 + nx * dx,
                         xy0[2] - dx / 2, xy0[2] - dx / 2 + ny * dx))
  r
}
# granice państw z pakietu maps; NA w danych rozdzielają osobne linie
mm <- maps::map("world", plot = FALSE, xlim = c(-10, 40), ylim = c(35, 65))
id <- cumsum(is.na(mm$x)); ok <- !is.na(mm$x)
granice <- project(vect(cbind(id = id[ok], part = 1, x = mm$x[ok], y = mm$y[ok]),
                        type = "lines", crs = "EPSG:4326"), lcc)

# --- 1) opad za całą symulację ---------------------------------------
opad <- ncvar_get(nc, "RAINNC") + ncvar_get(nc, "RAINC")    # suma narastająco [mm]
opad24 <- opad[, , length(czas)] - opad[, , 1]
r_opad <- do_rastra(opad24)
cat(sprintf("Maksimum opadu: %.0f mm\n", max(opad24)))

png("wrf_opad_24h_R.png", width = 1600, height = 1400, res = 200)
# paleta ColorBrewer YlGnBu – ta sama, której używa matplotlib (cmap="YlGnBu")
paleta_opad <- colorRampPalette(c("#FFFFD9", "#EDF8B1", "#C7E9B4", "#7FCDBB", "#41B6C4",
                                  "#1D91C0", "#225EA8", "#253494", "#081D58"))
plot(r_opad, col = paleta_opad(11), breaks = c(0, 1, 5, 10, 20, 40, 60, 80, 100, 150, 200, 300),
     main = sprintf("WRF 12 km: opad %s – %s UTC [mm]", format(czas[1], "%d.%m %H"), format(tail(czas, 1), "%d.%m %H")),
     axes = FALSE, mar = c(1, 1, 3, 6))
lines(granice, col = "grey30", lwd = 1)
off <- invisible(dev.off())

# --- 2) temperatura 2 m i wiatr 10 m w jednym terminie ----------------
k <- which(format(czas, "%H") == "12")[1]                      # 12 UTC pierwszego dnia
t2 <- ncvar_get(nc, "T2")[, , k] - 273.15
u10 <- ncvar_get(nc, "U10")[, , k]; v10 <- ncvar_get(nc, "V10")[, , k]
png("wrf_t2_wiatr_R.png", width = 1600, height = 1400, res = 200)
paleta_t <- colorRampPalette(c("#313695", "#4575B4", "#74ADD1", "#ABD9E9", "#E0F3F8", "#FFFFBF",
                               "#FEE090", "#FDAE61", "#F46D43", "#D73027", "#A50026"))
plot(do_rastra(t2), col = paleta_t(18), breaks = seq(-8, 28, 2), axes = FALSE, mar = c(1, 1, 3, 6),
     main = sprintf("WRF: temperatura 2 m [°C] i wiatr 10 m, %s UTC", format(czas[k], "%d.%m %H")))
lines(granice, col = "grey30")
# strzałki co 6. oczko (składowe u, v są względem siatki, a ta jest prawie północna)
co <- 6; ix <- seq(3, nx, co); iy <- seq(3, ny, co)
px <- xy0[1] + (rep(ix, length(iy)) - 1) * dx; py <- xy0[2] + (rep(iy, each = length(ix)) - 1) * dx
su <- as.vector(u10[ix, iy]); sv <- as.vector(v10[ix, iy]); sk <- 3000   # m na 1 m/s
arrows(px, py, px + su * sk, py + sv * sk, length = 0.04, col = "grey15")
off <- invisible(dev.off())

# --- 3) przebieg opadu w wybranym punkcie -----------------------------
punkt <- c(lon = 16.65, lat = 50.43)                           # Kłodzko
d <- (lon - punkt["lon"])^2 + (lat - punkt["lat"])^2
ij <- arrayInd(which.min(d), dim(d))
godzinowy <- diff(opad[ij[1], ij[2], ])
png("wrf_opad_klodzko_R.png", width = 1600, height = 900, res = 200)
par(mar = c(4.5, 4.5, 3, 1))
barplot(godzinowy, names.arg = format(czas[-1], "%H"), col = "#2F7F8F", border = NA,
        xlab = "godzina UTC (koniec przedziału)", ylab = "opad godzinowy [mm]",
        main = sprintf("WRF: opad w oczku najbliższym Kłodzka, suma %.0f mm", sum(godzinowy)))
off <- invisible(dev.off())
nc_close(nc)
cat("Zapisano: wrf_opad_24h_R.png, wrf_t2_wiatr_R.png, wrf_opad_klodzko_R.png\n")
