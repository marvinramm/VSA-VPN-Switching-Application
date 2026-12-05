#!/bin/bash
# Virtual screen that chiaki-ng draws on and Sunshine captures.
exec Xvfb "$DISPLAY" -screen 0 "${RESOLUTION}x24" -nolisten tcp -ac \
    +extension GLX +extension RANDR +extension RENDER -dpi 96
