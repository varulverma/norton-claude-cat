#!/usr/bin/env python3
"""Norton, the cat who lives on your screen, for Linux. How he looks and what he says is in ../norton.html, what he does in cat.py; this is
his window, his words and buttons, his menu, his sounds, and what ties the parts together.

    norton.py --start    run in the background       --stop    end it        --status   is it running?
    norton.py            run here, with messages     --check   is everything there that he needs?
"""
import array
import base64
import ctypes
import ctypes.util
import fcntl
import io
import json
import math
import os
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import threading
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT, ME = HERE.parent, HERE / 'norton.py'
sys.path.insert(0, str(HERE))
import agents
from agents import AGENTS, CONFIG, DATA
from calls import VOICE, is_app, open_app
from cat import Bag, Cat, read_design, read_wear

DESIGN, GOOD, LOG, STATE, LOCK = ROOT / 'norton.html', DATA / 'last-good.json', DATA / 'norton.log', DATA / 'state.txt', DATA / 'lock'
WAYLAND = os.environ.get('XDG_SESSION_TYPE') == 'wayland' or bool(os.environ.get('WAYLAND_DISPLAY'))
BOOT = CONFIG / 'autostart/norton-cat.desktop'
VOICE_DIR = DATA / 'voice'      # made by setup-voice.sh
MENU = dict(calls='Voice calls with {app}', agents='Tell me about other AI apps', none='None found on this computer', follow='Follow my cursor', treat='Give him a treat', play='Play with him', volume='Volume', silent='Off', size='Size', costume='Costume', plain='None',
            more='Make a costume...', noCostume="That costume can't be put on. Open his page from this menu and press Save to the app.")


def log(text):      # times, scores and results only, never words
    try:
        if LOG.exists() and LOG.stat().st_size > 256 * 1024: LOG.write_text('')
        with open(LOG, 'a', encoding='utf-8') as f: f.write(f'{time.strftime("%Y-%m-%d %H:%M:%S")}  {str(text)[:400]}\n')
    except OSError: pass
def running():
    """The process id of the Norton that runs now, or 0."""
    try: id_ = int(STATE.read_text('utf-8').split('\n')[0])
    except (OSError, ValueError): return 0
    try: return id_ if any(a.endswith(b'norton.py') for a in Path(f'/proc/{id_}/cmdline').read_bytes().split(b'\0')) else 0      # he may have been started with a short path
    except OSError: return 0
def state_text():
    try: return STATE.read_text('utf-8').split('\n')[1] if running() else 'Norton: off'
    except (OSError, IndexError): return 'Norton: starting'
def keep(name, text):
    try: (DATA / name).write_text(str(text), 'utf-8')
    except OSError as e: log(f'{name} not kept: {e}')
def kept(name, default):
    try: return (DATA / name).read_text('utf-8').strip()
    except (OSError, UnicodeDecodeError): return default
def open_file(path): subprocess.Popen(['xdg-open', str(path)], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True) if shutil.which('xdg-open') else log('no xdg-open')
def whole(n): return max(1, math.floor(n + 0.5))


# ---------------------------------------------------------------- on and off
def check():
    """What is missing, in words you can act on. An empty list: he can run."""
    bad = []
    if sys.version_info < (3, 10): bad.append('Python 3.10 or newer')
    try:
        import gi
        for n, v in ('Gtk', '3.0'), ('PangoCairo', '1.0'): gi.require_version(n, v)
    except (ImportError, ValueError): bad.append('GTK 3 for Python          (Debian, Ubuntu, Mint: python3-gi gir1.2-gtk-3.0 | Fedora: python3-gobject gtk3 | Arch: python-gobject gtk3)')
    try: import cairo; import gi._gi_cairo      # noqa: F401
    except ImportError: bad.append('cairo for Python          (Debian, Ubuntu, Mint: python3-gi-cairo | Fedora: python3-gobject python3-cairo | Arch: python-cairo)')
    try: import Xlib      # noqa: F401
    except ImportError: bad.append('Xlib for Python           (Debian, Ubuntu, Mint, Fedora: python3-xlib | Arch: python-xlib)')
    if not os.environ.get('DISPLAY'): bad.append('a desktop with X11 or XWayland (DISPLAY is not set)')
    if not DESIGN.exists(): bad.append(f'{DESIGN}: keep the linux folder inside Norton\'s own folder')
    return bad
def extras():
    out = []
    try:
        import gi; gi.require_version('Atspi', '2.0')
    except (ImportError, ValueError): out.append('Calls: install at-spi2-core and gir1.2-atspi-2.0 (Fedora, Arch: at-spi2-core)')
    if not shutil.which('claude-desktop'): out.append('Calls: the Claude desktop app is not installed')
    if not any(map(shutil.which, ('pw-play', 'paplay', 'aplay'))): out.append('Sounds: install pulseaudio-utils or alsa-utils')
    if not indicator(): out.append('An icon in the panel: install gir1.2-ayatanaappindicator3-0.1. Right-clicking him opens the same menu')
    if not (VOICE_DIR / 'bin/python').exists(): out.append('"Okay Claude": run linux/setup-voice.sh. Tapping him works without it')
    if WAYLAND: out.append('Wayland: he can\'t see your cursor or most windows. In an "X11" or "Xorg" session he can')
    return out
def indicator():
    try: import gi
    except ImportError: return None
    for n in 'AyatanaAppIndicator3', 'AppIndicator3':
        try:
            gi.require_version(n, '0.1')
            return getattr(__import__('gi.repository', fromlist=[n]), n)
        except (ValueError, ImportError, AttributeError): pass
def main():
    arg = sys.argv[1] if len(sys.argv) > 1 else ''
    if arg in ('-h', '--help') or arg not in ('', '--start', '--stop', '--status', '--check', '--boot'): print(__doc__); return 0 if arg in ('-h', '--help') else 2
    if arg == '--status': print(state_text()); return 0
    DATA.mkdir(parents=True, exist_ok=True)
    if arg == '--stop':
        id_ = running()
        if not id_: print('Norton is not running.'); return 0
        os.kill(id_, signal.SIGTERM)
        for _ in range(20):
            time.sleep(0.25)
            if running() != id_: print('Norton has stopped.'); return 0
        os.kill(id_, signal.SIGKILL); print('Norton has stopped (forced).'); return 0
    bad = check()
    if arg == '--check':
        print('\n'.join(['Missing:', *('  ' + b for b in bad)] if bad else ['Everything he needs is here.'])); print('\n'.join(['Optional:', *('  ' + e for e in extras())]) if extras() else 'All extras are here too.'); return bool(bad)
    if bad: print('Norton can\'t start yet. Missing:\n  ' + '\n  '.join(bad), file=sys.stderr); return 1
    if arg in ('--start', '--boot'):
        id_ = running()
        if id_: os.kill(id_, signal.SIGUSR1); print('Norton is already running.'); return 0      # and he comes out if he was hidden
        if arg == '--start' and not (DATA / 'met.txt').exists(): keep('met.txt', 'He opened his page for you. Delete this file and he does it again.'); open_file(DESIGN)      # the very first start opens his page, which begins with a walkthrough
        with open(DATA / 'last-start.txt', 'wb') as out: p = subprocess.Popen([sys.executable, str(ME)], stdin=subprocess.DEVNULL, stdout=out, stderr=out, start_new_session=True, cwd=str(ROOT))
        for _ in range(60):
            time.sleep(0.25)
            if p.poll() is not None: print(f'Norton stopped while starting:\n{(DATA / "last-start.txt").read_text("utf-8", "replace")[-2000:]}', file=sys.stderr); return 1
            if running() == p.pid: print(state_text()); return 0
        print(f'Not ready yet, see {LOG}'); return 1
    return run()


def load_design():
    try:
        html = DESIGN.read_text('utf-8'); return html, read_design(html), True
    except (OSError, ValueError) as e:
        log(f"norton.html can't be used: {e}")
        if not GOOD.exists(): raise SystemExit(f"norton.html can't be used: {e}")
        text = GOOD.read_text('utf-8')
        return text, read_design(text), False


def run():
    lock = open(LOCK, 'w')
    try: fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError: print('Norton is already running.'); return 0
    html, design, fresh = load_design()
    os.environ['GDK_BACKEND'] = 'x11'      # only X11 lets a program say where its window goes. Under Wayland this goes through XWayland
    os.environ['GDK_SCALE'] = '1'      # he counts in real screen pixels, so his own stay sharp
    add_fonts(html)
    from ui import App      # needs the lines above
    app = App(html, design, fresh)
    again = app.run()
    if again: lock.close(); os.execv(sys.executable, [sys.executable, str(ME)])
    return 0


def add_fonts(html):      # his letters are in norton.html too
    m = re.search(r'<style id="norton-font">(.*?)</style>', html, re.S)
    lib = ctypes.util.find_library('fontconfig')
    if not m or not lib: return
    try:
        fc = ctypes.CDLL(lib); fc.FcConfigAppFontAddFile.argtypes = [ctypes.c_void_p, ctypes.c_char_p]
        (DATA / 'font').mkdir(exist_ok=True)
        for weight, data in re.findall(r'font-weight:(\d+)[^}]*?base64,([^)]+)\)', m.group(1)):
            f = DATA / 'font' / f'{weight}.ttf'; data = base64.b64decode(data)
            if not f.exists() or f.read_bytes() != data: f.write_bytes(data)
            fc.FcConfigAppFontAddFile(None, os.fsencode(f))
    except (OSError, ValueError, AttributeError) as e: log(f'his letters are left out: {e}')


# ---------------------------------------------------------------- sounds, and the helpers that run beside him
def softer(wav, by):
    """The same sound at another volume, and how long it lasts. 16-bit WAV only."""
    import wave
    with wave.open(io.BytesIO(wav)) as w:
        if w.getsampwidth() != 2: raise ValueError('save it as a 16-bit WAV')
        p, a = w.getparams(), array.array('h', w.readframes(w.getnframes()))
    swap = sys.byteorder == 'big'
    if swap: a.byteswap()
    a = array.array('h', (int(v * by) for v in a))
    if swap: a.byteswap()
    out = io.BytesIO()
    with wave.open(out, 'wb') as w: w.setparams(p); w.writeframes(a.tobytes())
    return out.getvalue(), p.nframes / p.framerate


class Sounds:
    """Short WAV files in the folder sounds. A file named meow-3.wav is one more meow, so your own recordings go in the same way."""
    def __init__(self, rnd):
        self.rnd, self.all, self.last, self.free_at, self.playing, self.meowing = rnd, {}, {}, 0, None, 0
        self.dir = tempfile.TemporaryDirectory(prefix='norton-')
        self.player = next(([c] + a for c, a in (('pw-play', []), ('paplay', []), ('aplay', ['-q'])) if shutil.which(c)), None)
    def load(self, volume):
        self.all = {}
        if volume <= 0: self.hush(); return
        for f in sorted((ROOT / 'sounds').glob('*.wav')):
            try: data, long = softer(f.read_bytes(), min(volume, 100) / 100)
            except Exception as e: log(f'sound {f.name} left out: {e}'); continue
            to = Path(self.dir.name) / f.name; to.write_bytes(data); self.all.setdefault(re.sub(r'-\d+$', '', f.stem), []).append((to, long))
    def play(self, kind):
        """Gives how long it lasts, 0 when he stays quiet."""
        all_, now = self.all.get(kind), time.monotonic()
        if not all_ or not self.player or now < self.free_at: return 0
        n = self.rnd.randrange(len(all_))
        if len(all_) > 1 and n == self.last.get(kind): n = (n + 1) % len(all_)
        self.last[kind] = n; f, long = all_[n]; self.hush()
        try: self.playing = subprocess.Popen([*self.player, str(f)], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        except OSError as e: log(f'no sound: {e}'); return 0
        self.free_at = now + min(0.6, long)
        if kind == 'meow': self.meowing = now + long + 1.2
        return long
    def hush(self):
        if self.playing and self.playing.poll() is None: self.playing.terminate(); self.playing.wait()
        self.playing = None


class Helper:
    """A program that runs beside him and says things a line at a time. on_line and on_end run in his own thread."""
    def __init__(self, cmd, on_line, on_end):
        from gi.repository import GLib
        self.p = subprocess.Popen(cmd, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, encoding='utf-8', errors='replace', bufsize=1)
        self.on, self.err = True, ''
        def tell(f, x):
            if self.on: f(x)
            return False
        def errors(): self.err = ''.join(self.p.stderr.readlines()[-3:]).strip()
        def read():
            e = threading.Thread(target=errors, daemon=True); e.start()
            for l in self.p.stdout: GLib.idle_add(tell, on_line, l.strip())
            self.p.wait(); e.join(2); GLib.idle_add(tell, on_end, self.err)
        threading.Thread(target=read, daemon=True).start()
    def say(self, text):
        try: self.p.stdin.write(text + '\n'); self.p.stdin.flush(); return True
        except (OSError, ValueError): return False
    def stop(self): self.on = False; self.p.terminate()


class Loudness(threading.Thread):
    """How loud the voice app is, as one number, for his mouth. Only during a call. The sound itself goes nowhere: each piece is measured and forgotten."""
    def __init__(self, words): super().__init__(daemon=True); self.words, self.level, self.on = words, 0.0, threading.Event(); self.start()
    def stream(self):
        try: all_ = json.loads(subprocess.run(['pactl', '-f', 'json', 'list', 'sink-inputs'], capture_output=True, text=True, timeout=3).stdout or '[]')
        except (OSError, ValueError, subprocess.SubprocessError): return None
        for s in all_:
            p = s.get('properties', {})
            if any(is_app(str(p.get(k, '')), self.words) for k in ('application.name', 'application.process.binary')): return s.get('index')
    def run(self):
        while True:
            self.on.wait(); n = self.stream() if shutil.which('parec') and shutil.which('pactl') else None
            if n is None: time.sleep(3); continue
            p = subprocess.Popen(['parec', f'--monitor-stream={n}', '--raw', '--format=s16ne', '--channels=1', '--rate=8000', '--latency-msec=50', '--client-name=Norton'], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
            try:
                while self.on.is_set() and (b := p.stdout.read(800)): a = array.array('h', b[:len(b) // 2 * 2]); self.level = max(map(abs, a), default=0) / 32768
            finally: p.kill(); p.wait(); self.level = 0.0
            time.sleep(0.5)


if __name__ == '__main__': sys.exit(main())
