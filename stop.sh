#!/bin/sh
# Linux: stop Norton and close him completely. (Windows: stop.cmd)
exec python3 "$(dirname -- "$(readlink -f -- "$0")")/linux/norton.py" --stop
