#!/usr/bin/env python3
"""The link to Claude (or the voice app you chose). It finds the app's own call buttons by the names a screen reader would say, through AT-SPI,
and presses them when asked. Runs as a process of its own, so a slow or broken app never makes Norton stutter.

Reads one command a line: call, mute, end, audio, words on, words off. Writes one JSON line whenever something changed.
Try it by hand:   python3 calls.py claude --look       prints the buttons it can see
"""
import json
import os
import queue
import re
import shutil
import subprocess
import sys
import threading
import time

# The app he starts calls in. An update that renames its buttons means a change here, and in $VoiceApps in ../okay-claude.ps1.
# match: words in the name the app gives itself. run: commands that start it. scheme and url: a link that opens the last session.
VOICE = {
    'claude': dict(name='Claude', icon='claude', color='#D97757', match=['claude'], run=['claude-desktop'], start=['Talk to Claude', 'Use voice mode'], end=['End call', 'End voice mode'],
                   live=['End call', 'End voice mode'], mute=['Turn off microphone', 'Turn on microphone'], audio=['Audio settings'], url='claude://code/continue?session=last', spoken='Claude responded'),
    'codex': dict(name='Codex', icon='open', color='#1C0B1B', match=['chatgpt', 'codex'], run=['codex-desktop', 'chatgpt'], start=['Start voice chat', 'Start new voice chat'], end=['Stop voice chat'],
                  live=['Stop voice chat'], mute=[], audio=[], url='codex://threads/new'),
    'antigravity': dict(name='Antigravity', icon='open', color='#1C0B1B', match=['antigravity'], run=['antigravity'], start=['Start Voice mode', 'Start voice'], end=['End voice mode', 'End'],
                        live=['End voice mode', 'Mute mic', 'Unmute mic'], mute=['Mute mic', 'Unmute mic'], audio=[], url='antigravity://'),
}
MOST = 12000      # ponytail: a walk stops after this many things in the app's window. More than that and a button can be missed.


def is_app(name, words): return any(re.search(rf'(^|[^a-z]){re.escape(w)}([^a-z]|$)', (name or '').lower()) for w in words)
def open_app(app):      # starts it so that it shows its buttons to AT-SPI. When it runs already, this only brings it to the front.
    cmd = next((c for c in map(shutil.which, app['run']) if c), None)
    if not cmd: return False
    subprocess.Popen([cmd, '--force-renderer-accessibility'], env={**os.environ, 'ACCESSIBILITY_ENABLED': '1'}, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    return True


class Link:
    def __init__(self, app):
        import gi
        gi.require_version('Atspi', '2.0')
        from gi.repository import Atspi
        self.At, self.app = Atspi, app
        Atspi.init()
        Atspi.set_timeout(800, 3000)
        self.names = {n.lower() for k in ('start', 'end', 'live', 'mute', 'audio') for n in app[k]}
        self.seen, self.live, self.muted, self.audio, self.missed = [], False, False, False, 0
        self.words, self.said, self.since, self.why, self.told = False, None, 0, '', None

    def windows(self):
        desk = self.At.get_desktop(0)
        for i in range(desk.get_child_count()):
            try:
                a = desk.get_child_at_index(i)
                if a and is_app(a.get_name(), self.app['match']): yield a
            except Exception: pass      # it closed just now
    def walk(self, top):
        todo, n = [top], 0
        while todo and n < MOST:
            x = todo.pop(); n += 1
            try: yield x; todo += [c for c in (x.get_child_at_index(i) for i in range(min(x.get_child_count(), 2000) - 1, -1, -1)) if c]
            except Exception: pass
    def is_button(self, x):
        try:
            if (x.get_name() or '').strip().lower() not in self.names or x.get_role_name() not in ('push button', 'button', 'toggle button'): return False
            s = x.get_state_set(); return s.contains(self.At.StateType.ENABLED) or s.contains(self.At.StateType.SENSITIVE)
        except Exception: return False
    def look(self, all_=True):
        """The app's call buttons. all_=False only checks that the ones from last time are still there, which is much quicker."""
        still = [(x.get_name().strip().lower(), x) for x in (b for _, b in self.seen) if self.is_button(x)]
        if all_ or not still: still = [(x.get_name().strip().lower(), x) for w in self.windows() for x in self.walk(w) if self.is_button(x)]
        self.seen, was = still, self.live
        have = {n for n, _ in still}
        on = bool(have & {n.lower() for n in self.app['live']})
        self.missed = 0 if on else self.missed + 1
        self.live = on or (self.live and self.missed < 2)      # one missed look (the app redrawing) isn't the end of a call
        if on: self.muted = bool(have & {'turn on microphone', 'unmute mic'}); self.audio = bool(have & {n.lower() for n in self.app['audio']})
        if self.live and not was: self.since, self.said = int(time.time() * 1000) - 4000, None
        return on
    def press(self, names):
        names = [n.lower() for n in names]
        for n, b in self.seen:
            if n in names:
                try:
                    if b.get_n_actions() and b.do_action(0): return True
                except Exception: pass
        return False
    def call(self):
        app = self.app; name = app['name']
        if self.look(): return True
        until, tries = time.time() + 40, 0
        while not self.press(app['start']):
            if time.time() > until:
                self.why = f'{name} shows no "{app["start"][0]}" button. If {name} was already open, quit it completely and try again, so Norton can start it in the way that shows its buttons.'; return False
            tries += 1
            if tries == 2 and not open_app(app) and not any(True for _ in self.windows()): self.why = f'{name} is not installed'; return False
            if tries == 8: self.open_link()      # not in a session
            time.sleep(1); self.look()
        until = time.time() + 20
        while time.time() < until:
            time.sleep(0.4)
            if self.look(): return True
        self.why = 'pressed the button, but no call appeared'; return False
    def open_link(self):
        url = self.app['url']
        try: known = subprocess.run(['xdg-mime', 'query', 'default', 'x-scheme-handler/' + url.split(':')[0]], capture_output=True, text=True, timeout=5).stdout.strip()
        except (OSError, subprocess.SubprocessError): return
        if known: subprocess.Popen(['xdg-open', url], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    def read_spoken(self):
        """What Claude says aloud stands in its chat, in rows with "_spoken:" and an id. The id starts with the time it was made, so words from before this call are left alone.
        The names are the app's own and may change with an update. Then he shows no words, and the rest of the call still works."""
        best = None
        for w in self.windows():
            for x in self.walk(w):
                try: id_ = (x.get_attributes() or {}).get('id', '')
                except Exception: continue
                m = re.search(r'_spoken:([0-9a-f]{8})-([0-9a-f]{4})-', id_)
                if m and int(m[1] + m[2], 16) >= self.since: best = (id_, x)
        if not best: return
        text = []
        for x in self.walk(best[1]):
            try:
                if x.get_role_name() in ('static', 'label', 'text leaf') and x.get_name(): text.append(x.get_name())
            except Exception: pass
        if len(text) > 1 and text[0].startswith(self.app['spoken']): self.said = [best[0], re.sub(r'\s+', ' ', ' '.join(text[1:])).strip()]
    def tell(self, **more):
        s = dict(live=self.live, muted=self.muted, audio=self.audio, said=self.said, **more)
        if s != self.told or more: self.told = {k: s[k] for k in ('live', 'muted', 'audio', 'said')}; print(json.dumps(s), flush=True)


def main():
    app = VOICE[sys.argv[1]]
    link = Link(app)
    if '--look' in sys.argv:
        link.look(); print([w.get_name() for w in link.windows()], [n for n, _ in link.seen]); return
    todo = queue.Queue()
    def read():
        for l in sys.stdin: todo.put(l.strip())
        os._exit(0)      # Norton is gone
    threading.Thread(target=read, daemon=True).start()
    full, words_at, print_first = 0, 0, True
    while True:
        try: cmd = todo.get(timeout=0.5 if link.live else 2.5)
        except queue.Empty: cmd = None
        try:
            if cmd == 'call':
                link.why = ''; ok = link.call(); link.tell(result='connected' if ok else 'failed', why=link.why)
            elif cmd in ('mute', 'end', 'audio'): link.look(); link.press(app[cmd]); time.sleep(0.3); link.look()
            elif cmd in ('words on', 'words off'): link.words = cmd == 'words on'
            now = time.time()
            all_ = now - full > (2.5 if link.live else 6); t = time.time()
            link.look(all_)
            if all_: full = time.time() + 4 * (time.time() - t)      # a slow app is looked at less often
            if link.live and link.words and app.get('spoken') and now > words_at: t = time.time(); link.read_spoken(); words_at = time.time() + max(0.8, 2 * (time.time() - t))
            link.tell(**({'ready': True} if print_first else {})); print_first = False
        except Exception as e:
            print(json.dumps({'error': str(e)[:300], **({'result': 'failed', 'why': str(e)[:300]} if cmd == 'call' else {})}), flush=True); time.sleep(2)


if __name__ == '__main__':
    try: main()
    except (KeyboardInterrupt, BrokenPipeError): pass
