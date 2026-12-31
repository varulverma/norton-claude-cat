#!/bin/sh
# Starts Norton on a pretend screen (Xvfb) and plays with him: sh linux/test-screen.sh [folder for the pictures]
# Needs xvfb openbox picom xterm xdotool imagemagick dbus-x11. Your own Norton, his settings and your screen are left alone.
set -eu
here=$(cd "$(dirname "$0")/.." && pwd); out=${1:-/tmp/norton-pictures}; mkdir -p "$out"; out=$(cd "$out" && pwd)
if [ -z "${NORTON_TESTING:-}" ]; then
    home=$(mktemp -d); code=0
    env -u WAYLAND_DISPLAY -u XDG_RUNTIME_DIR NORTON_TESTING=1 NORTON_STRICT=1 HOME="$home" XDG_DATA_HOME="$home/data" XDG_CONFIG_HOME="$home/config" XDG_SESSION_TYPE=x11 \
        xvfb-run -a -s '-screen 0 1280x800x24' dbus-run-session -- sh "$0" "$out" || code=$?
    rm -rf -- "$home"; exit $code
fi
log="$XDG_DATA_HOME/norton-cat/norton.log"
trap 'cp "$log" "$out/log.txt" 2>/dev/null || true; python3 "$here/linux/norton.py" --stop >/dev/null 2>&1 || true' EXIT
fail() { echo "FAIL: $1" >&2; import -window root "$out/failed.png" || true; cat "$log" >&2 || true; exit 1; }
shot() { import -window root "$out/$1.png"; }
where() { eval "$(xdotool getwindowgeometry --shell "$1")"; }
openbox & sleep 1; picom --backend xrender & sleep 1; xsetroot -solid '#8fb6c9' 2>/dev/null || true
xterm -geometry 80x20+200+300 & sleep 2
mkdir -p "$XDG_DATA_HOME/norton-cat"; echo tested > "$XDG_DATA_HOME/norton-cat/met.txt"
sh "$here/start.sh" || fail 'he did not start'
sleep 3; shot 1-sits
cat=$(xdotool search --onlyvisible --name '^Norton$' | head -1); [ -n "$cat" ] || fail 'no cat on the screen'
where "$cat"; x=$((X + WIDTH / 2)); y=$((Y + HEIGHT / 2))
xdotool mousemove "$x" "$y"; sleep 0.5; xdotool click 1; sleep 1; shot 2-tapped
[ -n "$(xdotool search --onlyvisible --name "^Norton's buttons$")" ] || fail 'a tap did not open his buttons'
xdotool mousedown 1; sleep 0.2; for i in 1 2 3 4 5 6 7 8; do xdotool mousemove $((x - 60 * i)) $((y - 50 * i)); sleep 0.1; done; shot 3-held
where "$cat"; [ "$Y" -lt $((y - 200)) ] || fail 'he could not be picked up'
xdotool mouseup 1; sleep 4; shot 4-landed; where "$cat"
xdotool mousemove $((X + WIDTH / 2)) $((Y + HEIGHT / 2)); sleep 0.3; xdotool click 3; sleep 1; shot 5-menu; xdotool key Escape; sleep 0.5
xdotool mousemove 20 20; sleep 25; shot 6-by-himself
python3 "$here/linux/norton.py" --status | grep -q '^Norton: here' || fail 'he is gone'
if grep -E 'cat error|^.{21}error' "$log"; then fail 'there were errors'; fi
python3 "$here/linux/pretend_claude.py" & sleep 2      # calls: he finds the buttons, presses them, mutes and hangs up
(echo call; sleep 7; echo mute; sleep 4; echo end; sleep 8) | python3 "$here/linux/calls.py" claude > "$out/calls.txt" 2>&1 || true; cat "$out/calls.txt"
grep -q '"result": "connected"' "$out/calls.txt" || fail 'the call did not start'
grep -q '"live": true, "muted": true' "$out/calls.txt" || fail 'the call was not muted'
tail -1 "$out/calls.txt" | grep -q '"live": false' || fail 'the call did not end'
sh "$here/stop.sh" | grep -q stopped || fail 'he did not stop'
echo 'ALL PASSED'
