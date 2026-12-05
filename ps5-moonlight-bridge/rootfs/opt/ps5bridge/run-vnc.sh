#!/bin/bash
# VNC server for the browser setup page (noVNC). Only reachable through noVNC.
args=(-display "$DISPLAY" -forever -shared -rfbport 5959 -localhost -noxdamage -quiet)
if [ -f /tmp/vncpass ]; then args+=(-rfbauth /tmp/vncpass); else args+=(-nopw); fi
exec /opt/ps5bridge/wait-x.sh x11vnc "${args[@]}"
