#!/command/with-contenv sh
# shellcheck shell=sh
# s6-overlay cont-init hook for the optional gc-provider plugin.
# This file is intentionally not used as Docker ENTRYPOINT.

set -u

case "${GC_PROVIDER_ENABLED:-1}" in
    1|true|TRUE|True|yes|YES|Yes) ;;
    *)
        echo "[cont-init] gc-provider installation disabled (GC_PROVIDER_ENABLED=${GC_PROVIDER_ENABLED:-0})."
        exit 0
        ;;
esac

if ! command -v npx >/dev/null 2>&1; then
    echo "[cont-init] WARNING: npx is unavailable; skipping gc-provider installation." >&2
    exit 0
fi

hermes_home="${HERMES_HOME:-/opt/data}"
plugin_dir="${hermes_home}/plugins/model-providers/growthcircle"
npm_cache="${hermes_home}/.cache/npm"
gc_package="${GC_PROVIDER_PACKAGE:-gc-provider@0.1.30}"
install_timeout="${GC_PROVIDER_INSTALL_TIMEOUT:-180s}"
force_install=0

case "${GC_PROVIDER_FORCE_INSTALL:-0}" in
    1|true|TRUE|True|yes|YES|Yes) force_install=1 ;;
esac

# Avoid a network request and the installer's backup creation on every restart.
# Set GC_PROVIDER_FORCE_INSTALL=1 for one deployment to refresh the plugin.
if [ "$force_install" -eq 0 ] && [ -f "${plugin_dir}/plugin.yaml" ]; then
    echo "[cont-init] gc-provider is already installed; skipping."
    exit 0
fi

# stage2-hook has already remapped/chowned the hermes user before this 50-* hook.
# Keep npm cache and plugin-created files owned by that non-root runtime user.
if ! install -d -o hermes -g hermes "$npm_cache"; then
    echo "[cont-init] WARNING: cannot prepare npm cache; skipping gc-provider installation." >&2
    exit 0
fi

echo "[cont-init] Installing ${gc_package} for Hermes Agent..."
set -- s6-setuidgid hermes env \
    HOME="$hermes_home" \
    HERMES_HOME="$hermes_home" \
    npm_config_cache="$npm_cache" \
    npx --yes "$gc_package" gc-provider-install-hermes

install_ok=0
if command -v timeout >/dev/null 2>&1; then
    timeout "$install_timeout" "$@" && install_ok=1
else
    "$@" && install_ok=1
fi

if [ "$install_ok" -eq 1 ]; then
    echo "[cont-init] gc-provider plugin installed successfully."
else
    echo "[cont-init] WARNING: gc-provider installation failed or timed out; Hermes will continue without it." >&2
fi

exit 0
