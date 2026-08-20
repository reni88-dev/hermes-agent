#!/command/with-contenv sh
# shellcheck shell=sh
# s6-overlay cont-init hook:
#   1. Ensures /etc/machine-id exists (required by dbus/Hermes for stable identity).
#   2. Installs the optional gc-provider plugin.
# This file is intentionally not used as Docker ENTRYPOINT.

set -u

# ---------------------------------------------------------------------------
# 1. machine-id – must run as root before privilege-drop to the hermes user.
# ---------------------------------------------------------------------------
# Three-tier priority to give a stable identity across EasyPanel re-deploys:
#
#   Tier 1 – Host bind-mount  : /etc/machine-id mounted :ro from the host
#             → best option on plain Docker/VPS; already populated, skip all.
#
#   Tier 2 – Persistent volume: /opt/data/.machine-id saved on first boot
#             → restored on every subsequent re-deploy; survives image rebuild.
#
#   Tier 3 – Generate new ID  : first-ever boot with no mount and no saved ID
#             → create a fresh 32-hex ID, write it to /opt/data/.machine-id
#               for Tier 2 to pick up from now on.

MACHINE_ID_STORE="${HERMES_HOME:-/opt/data}/.machine-id"

if [ -s /etc/machine-id ]; then
    # Tier 1 – already populated (host mount or prior layer).
    echo "[cont-init] machine-id (host/layer): $(cat /etc/machine-id)"

    # Back up to volume so it survives future re-deploys even without the mount.
    if [ ! -f "$MACHINE_ID_STORE" ]; then
        cp /etc/machine-id "$MACHINE_ID_STORE"
        echo "[cont-init] machine-id saved to volume: $MACHINE_ID_STORE"
    fi

elif [ -s "$MACHINE_ID_STORE" ]; then
    # Tier 2 – restore from persistent volume (EasyPanel re-deploy path).
    echo "[cont-init] Restoring machine-id from volume: $MACHINE_ID_STORE"
    cp "$MACHINE_ID_STORE" /etc/machine-id
    chmod 444 /etc/machine-id
    echo "[cont-init] machine-id (restored): $(cat /etc/machine-id)"

else
    # Tier 3 – first boot with no mount and no saved ID; generate a fresh one.
    echo "[cont-init] No machine-id found – generating a new stable ID."
    if command -v dbus-uuidgen >/dev/null 2>&1; then
        dbus-uuidgen --ensure=/etc/machine-id
    else
        # Strip hyphens to match the 32-hex-char machine-id format.
        tr -d '-' < /proc/sys/kernel/random/uuid > /etc/machine-id
    fi
    chmod 444 /etc/machine-id

    # Persist to volume so Tier 2 kicks in on all future re-deploys.
    cp /etc/machine-id "$MACHINE_ID_STORE"
    echo "[cont-init] machine-id (new): $(cat /etc/machine-id) – saved to $MACHINE_ID_STORE"
fi

# ---------------------------------------------------------------------------
# 2. gc-provider plugin (optional)
# ---------------------------------------------------------------------------

hermes_home="${HERMES_HOME:-/opt/data}"

run_gc_provider_installer() {
    case "${GC_PROVIDER_ENABLED:-1}" in
        1|true|TRUE|True|yes|YES|Yes) ;;
        *)
            echo "[cont-init] gc-provider installation disabled (GC_PROVIDER_ENABLED=${GC_PROVIDER_ENABLED:-0})."
            return 0
            ;;
    esac

    if ! command -v npx >/dev/null 2>&1; then
        echo "[cont-init] WARNING: npx is unavailable; skipping gc-provider installation." >&2
        return 0
    fi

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
        return 0
    fi

    # stage2-hook has already remapped/chowned the hermes user before this 50-* hook.
    # Keep npm cache and plugin-created files owned by that non-root runtime user.
    if ! install -d -o hermes -g hermes "$npm_cache"; then
        echo "[cont-init] WARNING: cannot prepare npm cache; skipping gc-provider installation." >&2
        return 0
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
}

run_gc_provider_installer

# ---------------------------------------------------------------------------
# 3. freebuff coding agent – verify availability & auto-sync binary version
# ---------------------------------------------------------------------------

if command -v freebuff >/dev/null 2>&1; then
    npm_freebuff_ver="$(node -p "try { require('/usr/local/lib/node_modules/freebuff/package.json').version } catch(e) { '' }" 2>/dev/null || true)"
    current_bin_ver="$(s6-setuidgid hermes env HOME="${hermes_home}" freebuff --version 2>/dev/null || echo '')"

    # Jika versi binary di persistent volume tidak cocok dengan npm wrapper di image, bersihkan cache
    if [ -n "$npm_freebuff_ver" ] && [ -n "$current_bin_ver" ] && [ "$npm_freebuff_ver" != "$current_bin_ver" ]; then
        echo "[cont-init] Freebuff version mismatch detected (npm wrapper: $npm_freebuff_ver vs runtime binary: $current_bin_ver). Syncing binary..."
        rm -rf "${hermes_home}/home/.config/manicode/freebuff" \
               "${hermes_home}/.config/manicode/freebuff" \
               "/root/.config/manicode/freebuff"
        # Trigger download binary versi yang sesuai sebagai user hermes
        s6-setuidgid hermes env HOME="${hermes_home}" freebuff --version >/dev/null 2>&1 || true
    fi

    echo "[cont-init] freebuff coding agent is available: $(s6-setuidgid hermes env HOME="${hermes_home}" freebuff --version 2>/dev/null || echo 'version unknown')"
else
    echo "[cont-init] WARNING: freebuff is not installed; coding agent unavailable." >&2
fi

exit 0
