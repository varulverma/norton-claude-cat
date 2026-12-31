#!/bin/sh
# Adds "Okay Claude" to Norton: the offline speech recogniser Vosk and a small English voice model (about 40 MB to download).
# Everything goes into ~/.local/share/norton-cat/voice. To take it out again: sh setup-voice.sh --remove
set -eu
dir="${XDG_DATA_HOME:-$HOME/.local/share}/norton-cat/voice"
model=vosk-model-small-en-us-0.15
if [ "${1:-}" = --remove ]; then rm -rf -- "$dir"; echo "Removed. Restart Norton: sh stop.sh, then sh start.sh"; exit 0; fi
command -v parec >/dev/null || command -v arecord >/dev/null || { echo "Install pulseaudio-utils or alsa-utils first: he needs it to hear the microphone." >&2; exit 1; }
rm -rf -- "$dir"; mkdir -p -- "$dir"
trap 'rm -rf -- "$dir"; echo "That did not work, so nothing was left behind." >&2' EXIT
python3 -m venv "$dir" || { echo "Python can't make a virtual environment. On Debian, Ubuntu and Mint: sudo apt install python3-venv" >&2; exit 1; }
"$dir/bin/python" -m pip install --quiet --disable-pip-version-check vosk
echo "Getting the voice model from alphacephei.com, the makers of Vosk..."
"$dir/bin/python" - "$dir" "$model" <<'PY'
import os, sys, urllib.request, zipfile
folder, name = sys.argv[1:]
z = os.path.join(folder, 'model.zip')
urllib.request.urlretrieve(f'https://alphacephei.com/vosk/models/{name}.zip', z)
with zipfile.ZipFile(z) as f: f.extractall(folder)
os.rename(os.path.join(folder, name), os.path.join(folder, 'model')); os.remove(z)
PY
"$dir/bin/python" -c 'import sys, vosk; vosk.SetLogLevel(-1); vosk.Model(sys.argv[1])' "$dir/model"
trap - EXIT
echo 'Done. Restart Norton (sh stop.sh, then sh start.sh) and say "Okay Claude".'
