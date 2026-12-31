#!/bin/sh
# Linux: start Norton. He walks in at the bottom right of your screen. (Windows: start.cmd)
exec python3 "$(dirname -- "$(readlink -f -- "$0")")/linux/norton.py" "${1:---start}"
