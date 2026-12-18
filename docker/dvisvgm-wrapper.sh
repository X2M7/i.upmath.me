#!/bin/sh
# Use the frozen TeX Live tree rather than Debian kpathsea defaults.
export TEXMFCNF=/usr/local/texlive/2025:/usr/local/texlive/2025/texmf-dist/web2c
export TEXMFROOT=/usr/local/texlive/2025
exec /opt/texlive/bin/dvisvgm-upmath "$@"
