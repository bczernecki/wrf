# =====================================================================
#  WRF 4.7.1 + WPS 4.6.0 w Dockerze – obraz do zajęć MMPA (UAM)
#  Kompilacja: gfortran + OpenMPI (dmpar), NetCDF z repozytorium Ubuntu
#  Budowanie (ok. 30–60 min):  docker build -t mmpa-wrf .
# =====================================================================
FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
      build-essential gfortran m4 csh perl file git ca-certificates curl wget \
      libnetcdf-dev libnetcdff-dev netcdf-bin \
      libopenmpi-dev openmpi-bin \
      libpng-dev zlib1g-dev cmake \
      python3 time && \
    rm -rf /var/lib/apt/lists/*

ENV NETCDF=/opt/netcdf \
    NETCDF_classic=1 \
    WRFIO_NCD_LARGE_FILE_SUPPORT=1 \
    JASPERLIB=/usr/local/lib \
    JASPERINC=/usr/local/include \
    OMPI_ALLOW_RUN_AS_ROOT=1 \
    OMPI_ALLOW_RUN_AS_ROOT_CONFIRM=1

# WRF szuka bibliotek w $NETCDF/lib, a Ubuntu trzyma je w /usr/lib/x86_64-linux-gnu
RUN mkdir -p /opt/netcdf/lib && ln -s /usr/include /opt/netcdf/include && \
    ln -s /usr/lib/x86_64-linux-gnu/libnetcdf* /opt/netcdf/lib/

WORKDIR /opt
# JasPer (dekodowanie GRIB2 w ungrib) – w Ubuntu 24.04 nie ma pakietu, więc kompilujemy.
# Wersja 2.x, bo WPS 4.6 używa funkcji jpc_decode, której nie ma w JasPer 3 i 4.
RUN git clone --depth 1 --branch version-2.0.33 https://github.com/jasper-software/jasper.git jasper-src && \
    cmake -S jasper-src -B jasper-build -DCMAKE_INSTALL_PREFIX=/usr/local \
          -DJAS_ENABLE_DOC=OFF -DJAS_ENABLE_PROGRAMS=OFF -DCMAKE_BUILD_TYPE=Release && \
    cmake --build jasper-build -j 4 && cmake --install jasper-build && ldconfig && \
    rm -rf jasper-src jasper-build

# WRF: konfiguracja 34 = GNU (gfortran/gcc) dmpar, 1 = podstawowy nesting
RUN git clone --depth 1 --branch v4.7.1 --recurse-submodules https://github.com/wrf-model/WRF.git WRF && \
    cd WRF && printf '34\n1\n' | ./configure && \
    ./compile -j 4 em_real > compile.log 2>&1 ; \
    ls -l main/wrf.exe main/real.exe || (tail -50 compile.log; exit 1)

# WPS: konfiguracja 3 = Linux gfortran dmpar
RUN git clone --depth 1 --branch v4.6.0 https://github.com/wrf-model/WPS.git WPS && \
    cd WPS && export WRF_DIR=/opt/WRF && printf '3\n' | ./configure && \
    ./compile > compile.log 2>&1 ; \
    ls -l geogrid.exe ungrib.exe metgrid.exe || (tail -50 compile.log; exit 1)

ENV PATH=/opt/WRF/main:/opt/WPS:$PATH
WORKDIR /zajecia
CMD ["/bin/bash"]
