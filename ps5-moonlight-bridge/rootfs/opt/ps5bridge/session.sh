#!/bin/bash
# Called by Sunshine when a Moonlight session starts or ends (see apps.json).
#   start : stream straight to the PS5 (if PS5_HOST/PS5_NICKNAME are set)
#   stop  : back to the chiaki-ng menu
#   menu  : make sure the chiaki-ng menu is open
ctl() { supervisorctl -c /opt/ps5bridge/supervisord.conf "$@" >/dev/null 2>&1 || true; }

case "${1:-}" in
    start)
        if [ -n "${PS5_HOST}" ] && [ -n "${PS5_NICKNAME}" ]; then
            ctl stop chiaki
            ctl start chiaki-stream
        else
            ctl start chiaki
        fi
        ;;
    stop|menu)
        ctl stop chiaki-stream
        ctl start chiaki
        ;;
    *)
        echo "Verwendung: $0 start|stop|menu" >&2
        exit 1
        ;;
esac
exit 0
