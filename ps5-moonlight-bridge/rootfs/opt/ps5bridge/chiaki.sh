#!/bin/bash
# Starts chiaki-ng, either as menu ("gui") or straight into the stream ("stream").
set -euo pipefail
mode="${1:-gui}"

# Vulkan driver chosen in entrypoint.sh
if [ -s /tmp/vulkan.env ]; then set -a; . /tmp/vulkan.env; set +a; fi

export QT_QPA_PLATFORM=xcb
export QT_X11_NO_MITSHM=1
export SDL_AUDIODRIVER=pulseaudio
export SDL_AUDIO_DRIVER=pulseaudio
# No udev in the container: SDL watches /dev/input itself for new controllers.
export SDL_JOYSTICK_DISABLE_UDEV=1
export SDL_JOYSTICK_HIDAPI=0

/opt/ps5bridge/wait-x.sh true

CHIAKI=/opt/chiaki-ng/AppRun

if [ "$mode" = "stream" ]; then
    if [ -z "${PS5_HOST}" ] || [ -z "${PS5_NICKNAME}" ]; then
        echo "[ps5bridge] PS5_HOST und PS5_NICKNAME fehlen, Direktstart nicht möglich. Öffne das Menü."
        exit 0
    fi
    args=(--fullscreen --exit-app-on-stream-exit)
    [ -n "${PS5_PASSCODE}" ] && args+=(--passcode "${PS5_PASSCODE}")
    echo "[ps5bridge] Verbinde mit ${PS5_NICKNAME} (${PS5_HOST})"
    rc=0
    "$CHIAKI" "${args[@]}" stream "${PS5_NICKNAME}" "${PS5_HOST}" || rc=$?
    echo "[ps5bridge] Stream beendet (Code $rc), zurück zum Menü"
    supervisorctl -c /opt/ps5bridge/supervisord.conf start chiaki >/dev/null 2>&1 || true
    exit 0
fi

exec "$CHIAKI"
