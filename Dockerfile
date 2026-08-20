# =============================================================================
# Hermes Agent v0.18.2 (v2026.7.7.2) - Easypanel / ARM64
# =============================================================================
# The pinned upstream manifest contains both linux/amd64 and linux/arm64.
# Docker/BuildKit automatically selects the native architecture of the server.
#
# IMPORTANT:
# - Do not override ENTRYPOINT in Easypanel. The upstream /init entrypoint is
#   s6-overlay PID 1 and is required for volume setup and service supervision.
# - Keep the command as "gateway run". The upstream wrapper turns this into a
#   supervised gateway plus a heartbeat process; do not replace it with sleep.
# =============================================================================

FROM nousresearch/hermes-agent:v2026.7.7.2@sha256:9c841866021c54c4596849f6135717e8a4d52ba510b7f52c50aef1de1a283973

LABEL org.opencontainers.image.title="Hermes Agent for Easypanel" \
      org.opencontainers.image.description="Hermes Agent v0.18.2 deployment image for amd64/arm64 Easypanel servers" \
      org.opencontainers.image.version="0.18.2" \
      org.opencontainers.image.source="https://github.com/NousResearch/hermes-agent"

USER root

ENV TZ=Asia/Jakarta

# Convenience tools for the Easypanel terminal. Both packages are available on
# Debian arm64 and amd64, so this layer remains architecture-neutral.
RUN apt-get update \
    && apt-get install -y --no-install-recommends vim nano \
    && rm -rf /var/lib/apt/lists/*

# Install freebuff AI coding agent CLI globally.
# Override at build time: docker build --build-arg FREEBUFF_VERSION=x.y.z
ARG FREEBUFF_VERSION=0.0.149
RUN npm install -g "freebuff@${FREEBUFF_VERSION}" \
    && npm cache clean --force \
    && freebuff --version || echo "[build] freebuff installed"

# Optional gc-provider installer. It is an s6 cont-init hook, not the container
# entrypoint. The hook runs after the upstream volume/user initialization.
COPY --chmod=0755 entrypoint.sh /etc/cont-init.d/50-gc-provider

VOLUME ["/opt/data"]

# Metadata only. Publish or route these ports explicitly in Easypanel:
#   8642 - optional OpenAI-compatible API server / health endpoint
#   9119 - optional Hermes dashboard (v0.18.x; no longer port 3000)
EXPOSE 8642 9119

# Inherited ENTRYPOINT:
#   ["/init", "/opt/hermes/docker/main-wrapper.sh"]
# gateway run is detected by Hermes and supervised by s6-overlay.
CMD ["gateway", "run"]
