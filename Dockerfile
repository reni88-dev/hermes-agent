# =============================================================================
# Hermes Agent v0.17.0 — Easypanel Deployment
# =============================================================================
# Base image: nousresearch/hermes-agent (pinned v2026.6.19 = v0.17.0)
# Arsitektur: s6-overlay sebagai PID 1, supervises gateway + dashboard.
#
# Alur deploy di Easypanel:
#   1. Deploy Dockerfile ini → container hidup dengan s6-overlay
#   2. Jika config belum ada → buka terminal, jalankan: hermes setup
#   3. Restart container → gateway + dashboard otomatis jalan
#   4. gc-provider plugin otomatis diinstall setiap container start
#
# PENTING: JANGAN override ENTRYPOINT — s6-overlay /init harus jadi PID 1.
# =============================================================================

FROM nousresearch/hermes-agent:v2026.6.19

# --- Timezone ---
ENV TZ=Asia/Jakarta

# --- Text editors (vim/nano untuk convenience di terminal Easypanel) ---
RUN apt-get update && apt-get install -y --no-install-recommends vim nano \
    && rm -rf /var/lib/apt/lists/*

# --- gc-provider plugin install hook ---
# Script ini dijalankan oleh s6-overlay cont-init.d saat container start.
# Node.js + npx sudah bundled di base image (Node 22 LTS).
COPY entrypoint.sh /etc/cont-init.d/50-gc-provider
RUN chmod +x /etc/cont-init.d/50-gc-provider

# --- Persistent data ---
VOLUME ["/opt/data"]

# --- CMD: keep container alive for s6-overlay ---
# ENTRYPOINT default dari base image = ["/init", "/opt/hermes/docker/main-wrapper.sh"]
# main-wrapper.sh routing:
#   - no args    → exec `hermes` (interactive CLI — GAGAL tanpa terminal!)
#   - executable → exec langsung (sleep, bash, dll)
#   - lainnya    → exec `hermes <args>` (subcommand passthrough)
#
# Kita pass "sleep infinity" sebagai CMD agar main-wrapper.sh mendeteksinya
# sebagai executable dan menjalankannya sebagai keep-alive process.
# Gateway + dashboard tetap jalan sebagai s6 supervised services, terpisah
# dari CMD — jadi container hidup dan semua services berjalan.
CMD ["sleep", "infinity"]
