# PS5 Moonlight Bridge
#
# chiaki-ng (PS5/PS4 Remote Play) runs on a virtual X display. Sunshine captures
# that display and sound and streams them to any Moonlight client. Controller
# input from Moonlight reaches chiaki-ng as a virtual gamepad and is passed on
# to the PlayStation.

FROM ubuntu:24.04

ARG DEBIAN_FRONTEND=noninteractive
# Leave empty to take the latest GitHub release, or pin a direct download URL.
ARG CHIAKI_URL=""
ARG SUNSHINE_URL=""

RUN apt-get update && apt-get install -y --no-install-recommends \
        ca-certificates curl jq \
        supervisor tini \
        xvfb x11vnc novnc websockify openbox x11-utils x11-xserver-utils xdotool \
        pulseaudio pulseaudio-utils \
        python3 python3-evdev python3-xlib \
        mesa-vulkan-drivers libvulkan1 vulkan-tools \
        libgl1 libegl1 libgles2 libgl1-mesa-dri \
        libva2 libva-drm2 libva-x11-2 libva-wayland2 mesa-va-drivers intel-media-va-driver vainfo \
        libpipewire-0.3-0t64 libasound2t64 libpulse0 \
        libxcb-cursor0 libxkbcommon0 libxkbcommon-x11-0 libxcb-icccm4 libxcb-image0 \
        libxcb-keysyms1 libxcb-randr0 libxcb-render-util0 libxcb-shape0 libxcb-xinerama0 \
        libxcb-xkb1 libxcb-xfixes0 libxcb-sync1 libxcb-glx0 libx11-xcb1 \
        libxcomposite1 libxdamage1 libxrandr2 libxtst6 libxi6 libxss1 libxkbfile1 \
        libfontconfig1 libfreetype6 fonts-dejavu-core fonts-noto-core \
        libdbus-1-3 dbus-x11 libnss3 libwayland-client0 libwayland-egl1 libwayland-cursor0 \
        libsecret-1-0 \
    && rm -rf /var/lib/apt/lists/*

# Sunshine (streaming host for Moonlight), Ubuntu 24.04 package.
RUN set -eux; \
    url="$SUNSHINE_URL"; \
    if [ -z "$url" ]; then \
        url="$(curl -fsSL https://api.github.com/repos/LizardByte/Sunshine/releases/latest \
              | jq -r '.assets[].browser_download_url' \
              | grep -iE 'ubuntu[-_]?24\.04[-_]amd64\.deb$' | head -n1)"; \
    fi; \
    test -n "$url"; echo "Sunshine: $url"; \
    curl -fsSL -o /tmp/sunshine.deb "$url"; \
    apt-get update; \
    apt-get install -y --no-install-recommends /tmp/sunshine.deb; \
    rm -rf /tmp/sunshine.deb /var/lib/apt/lists/*

# chiaki-ng (Remote Play client), unpacked from the official AppImage so it
# needs no FUSE inside the container.
RUN set -eux; \
    url="$CHIAKI_URL"; \
    if [ -z "$url" ]; then \
        url="$(curl -fsSL https://api.github.com/repos/streetpea/chiaki-ng/releases/latest \
              | jq -r '.assets[].browser_download_url' \
              | grep -iE 'appimage' | grep -iE 'x86_64|amd64' | grep -viE '\.(zsync|sha256|sig)$' | head -n1)"; \
    fi; \
    test -n "$url"; echo "chiaki-ng: $url"; \
    curl -fsSL -o /tmp/chiaki.AppImage "$url"; \
    chmod +x /tmp/chiaki.AppImage; \
    cd /opt && /tmp/chiaki.AppImage --appimage-extract >/dev/null; \
    mv /opt/squashfs-root /opt/chiaki-ng; \
    chmod -R a+rX /opt/chiaki-ng; \
    rm /tmp/chiaki.AppImage

COPY rootfs/ /
RUN chmod +x /opt/ps5bridge/*.sh /opt/ps5bridge/*.py

ENV HOME=/config \
    XDG_RUNTIME_DIR=/tmp/runtime \
    DISPLAY=:99 \
    PULSE_SERVER=unix:/tmp/pulse/native \
    RESOLUTION=1920x1080 \
    NOVNC_PORT=6080 \
    VNC_PASSWORD="" \
    SUNSHINE_USER="" \
    SUNSHINE_PASS="" \
    SUNSHINE_NAME="PS5 Remote Play" \
    SUNSHINE_ENCODER="" \
    SUNSHINE_GAMEPAD="x360" \
    VULKAN_DRIVER="software" \
    PS5_HOST="" \
    PS5_NICKNAME="" \
    PS5_PASSCODE="" \
    INPUT_BRIDGE="true"

VOLUME /config
# Host networking is recommended (PS5 discovery + Moonlight). For reference:
# Sunshine 47984-47990/tcp, 48010/tcp, 47998-48000/udp; noVNC 6080/tcp.
EXPOSE 47984/tcp 47989/tcp 47990/tcp 48010/tcp 47998/udp 47999/udp 48000/udp 6080/tcp

ENTRYPOINT ["/usr/bin/tini", "--", "/opt/ps5bridge/entrypoint.sh"]
