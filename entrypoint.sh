#!/bin/sh
# =============================================================================
# 50-gc-provider — s6-overlay cont-init.d hook
# =============================================================================
# Dijalankan otomatis oleh s6-overlay saat container start (sebelum services).
# Menginstall gc-provider plugin untuk Hermes Agent.
#
# Node.js + npx sudah tersedia dari base image (Node 22 LTS).
# Jika install gagal, container tetap lanjut (non-fatal).
# =============================================================================

echo "[cont-init] Installing gc-provider plugin..."
if npx --yes gc-provider@latest gc-provider-install-hermes; then
    echo "[cont-init] gc-provider plugin berhasil diinstall."
else
    echo "[cont-init] WARNING: Gagal install gc-provider plugin. Lanjut tanpa plugin."
fi
