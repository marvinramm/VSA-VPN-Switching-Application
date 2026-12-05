#!/bin/bash
# Prepares /config and the runtime directories, then hands over to supervisord.
set -euo pipefail

log() { echo "[ps5bridge] $*"; }

mkdir -p "$XDG_RUNTIME_DIR" /tmp/pulse /config/sunshine /config/.config /config/logs
chmod 700 "$XDG_RUNTIME_DIR"

# --- Checks -----------------------------------------------------------------
[ -w /dev/uinput ] || log "WARNUNG: /dev/uinput fehlt. Controller-Eingaben aus Moonlight funktionieren nicht (--device /dev/uinput)."
[ -d /dev/input ] || log "WARNUNG: /dev/input fehlt. Bitte /dev/input:/dev/input einbinden."
if [ -d /dev/dri ]; then log "GPU gefunden: $(ls /dev/dri | tr '\n' ' ')"; fi

# --- Vulkan driver for chiaki-ng's renderer ------------------------------------
if [ "$VULKAN_DRIVER" = "software" ]; then
    icd="$(ls /usr/share/vulkan/icd.d/lvp_icd*.json 2>/dev/null | head -n1 || true)"
    if [ -n "$icd" ]; then
        printf 'VK_ICD_FILENAMES=%s\nVK_DRIVER_FILES=%s\n' "$icd" "$icd" > /tmp/vulkan.env
        log "Vulkan: Software (lavapipe)"
    else
        : > /tmp/vulkan.env
        log "WARNUNG: lavapipe nicht gefunden, Vulkan automatisch"
    fi
else
    : > /tmp/vulkan.env
    log "Vulkan: automatisch"
fi

# --- Sunshine configuration -------------------------------------------------------
CONF=/config/sunshine/sunshine.conf
touch "$CONF"

# set_conf KEY VALUE : replace the key's line in sunshine.conf, or append it.
set_conf() {
    local key="$1" value="$2"
    if grep -qE "^[[:space:]]*${key}[[:space:]]*=" "$CONF"; then
        local esc
        esc="$(printf '%s' "$value" | sed -e 's/[\/&|]/\\&/g')"
        sed -i -E "s|^[[:space:]]*${key}[[:space:]]*=.*|${key} = ${esc}|" "$CONF"
    else
        echo "${key} = ${value}" >> "$CONF"
    fi
}

set_conf sunshine_name "$SUNSHINE_NAME"
set_conf capture x11
set_conf audio_sink chiaki
set_conf file_apps /config/sunshine/apps.json
set_conf credentials_file /config/sunshine/sunshine_state.json
set_conf file_state /config/sunshine/sunshine_state.json
set_conf pkey /config/sunshine/credentials/cakey.pem
set_conf cert /config/sunshine/credentials/cacert.pem
set_conf log_path /config/logs/sunshine.log
set_conf origin_web_ui_allowed lan
[ -n "$SUNSHINE_ENCODER" ] && set_conf encoder "$SUNSHINE_ENCODER"
[ -n "$SUNSHINE_GAMEPAD" ] && set_conf gamepad "$SUNSHINE_GAMEPAD"
mkdir -p /config/sunshine/credentials

if [ ! -f /config/sunshine/apps.json ]; then
    cp /opt/ps5bridge/apps.json /config/sunshine/apps.json
    log "apps.json angelegt"
fi

if [ -n "$SUNSHINE_USER" ] && [ -n "$SUNSHINE_PASS" ]; then
    sunshine "$CONF" --creds "$SUNSHINE_USER" "$SUNSHINE_PASS" >/dev/null 2>&1 \
        && log "Sunshine-Login gesetzt für Benutzer '$SUNSHINE_USER'" \
        || log "WARNUNG: Sunshine-Login konnte nicht gesetzt werden"
fi

# --- VNC password (optional) ------------------------------------------------------
rm -f /tmp/vncpass
if [ -n "$VNC_PASSWORD" ]; then
    x11vnc -storepasswd "$VNC_PASSWORD" /tmp/vncpass >/dev/null 2>&1
fi

# Old X lock files from a previous run would stop Xvfb from starting.
rm -f /tmp/.X99-lock /tmp/.X11-unix/X99

log "Start. Einrichtung im Browser: http://<server-ip>:${NOVNC_PORT}/vnc.html"
log "Sunshine-Weboberfläche: https://<server-ip>:47990"
exec /usr/bin/supervisord -n -c /opt/ps5bridge/supervisord.conf
