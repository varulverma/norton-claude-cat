#!/usr/bin/env python3
"""Lets AI agents tell Norton what they are doing, so he can say "Codex needs you" or "Codex is done". The Linux twin of ../agents.ps1.

Every agent here can run a small command of yours when it starts, waits or finishes (they call these hooks). This adds that
command to the agent's own settings, and takes it out again. The command writes one word to a file and reads nothing.

    python3 agents.py                      which agents are on this computer, and which are connected
    python3 agents.py --connect codex      (or --remove codex; or all)

Any other agent: let it run   ~/.local/share/norton-cat/agent.sh its-name work     (or ask, done, gone)
"""
import copy
import json
import os
import re
import shlex
import shutil
import sys
import time
from pathlib import Path

HOME = Path.home()
CONFIG = Path(os.environ.get('XDG_CONFIG_HOME') or HOME / '.config')
DATA = Path(os.environ.get('XDG_DATA_HOME') or HOME / '.local/share') / 'norton-cat'
NEWS, TELLER = DATA / 'news', DATA / 'agent.sh'
OURS = re.compile(r'norton-cat/agent\.sh')

# found: a folder that says it is here. file: where its hooks live. app: words in its window's class, if it has a window. note: what you still have to do.
AGENTS = {
    'claude': dict(name='Claude', found=[HOME / '.claude'], file=HOME / '.claude/settings.json', app=['claude'], note='New sessions tell him. Open ones after a restart.'),
    'codex': dict(name='Codex', found=[HOME / '.codex'], file=HOME / '.codex/hooks.json', app=['chatgpt', 'codex'], note='Codex asks you to trust the new hooks once: type /hooks in Codex.'),
    'antigravity': dict(name='Antigravity', found=[HOME / '.gemini' / n for n in ('antigravity', 'antigravity-cli', 'antigravity-ide')], file=HOME / '.gemini/config/hooks.json', app=['antigravity'], note='Works for the app, the CLI and the IDE. Restart it once.'),
    'cursor': dict(name='Cursor', found=[HOME / '.cursor'], file=HOME / '.cursor/hooks.json', app=['cursor'], note='Cursor can say when it starts and stops, not when it waits for you. Restart it once.'),
    'gemini': dict(name='Gemini', found=[HOME / '.gemini/settings.json'], file=HOME / '.gemini/settings.json', app=[], note='New sessions tell him.'),
    'copilot': dict(name='Copilot', found=[HOME / '.copilot'], file=HOME / '.copilot/hooks/norton.json', own=True, app=[], note='New Copilot CLI sessions tell him.'),
    'opencode': dict(name='OpenCode', found=[CONFIG / 'opencode'], file=CONFIG / 'opencode/plugins/norton.js', own=True, app=['opencode'], note='For OpenCode 1. Restart it once.'),
}
TELLER_TEXT = '''#!/bin/sh
# An AI agent runs this to tell Norton what it is doing: agent.sh codex work, ask, done or gone (stopped by you).
# It writes that one word, reads nothing, and answers "nothing to add".
case "$1" in ''|*[!A-Za-z0-9._-]*|.*) echo '{}'; exit 0;; esac
dir=$(dirname -- "$0")/news
mkdir -p -- "$dir" 2>/dev/null
printf '%s\\n' "$2" > "$dir/$1.txt" 2>/dev/null
echo '{}'
exit 0
'''
OPENCODE = '''// Tells Norton, the cat on your screen, when OpenCode works, waits or is done. Made by agents.py; delete this file to disconnect.
import { mkdirSync, writeFileSync } from "node:fs"
const folder = FOLDER
const tell = what => { try { mkdirSync(folder, { recursive: true }); writeFileSync(folder + "/opencode.txt", what) } catch {} }
export const Norton = async () => ({
  event: async ({ event }) => {
    if (event.type === "session.status" && event.properties?.status?.type === "busy") tell("work")
    if (event.type === "permission.asked" || event.type === "permission.updated" || event.type === "question.asked") tell("ask")
    if (event.type === "session.idle") tell("done")
  },
})
'''


def found(id_): return any(p.exists() for p in AGENTS[id_]['found'])
def connected(id_):
    a = AGENTS[id_]
    try: return a['file'].exists() and (bool(a.get('own')) or bool(OURS.search(a['file'].read_text('utf-8'))))
    except (OSError, UnicodeDecodeError): return False
def ours(x): return bool(OURS.search(json.dumps(x)))
def line(id_, what): return f'{shlex.quote(TELLER.as_posix())} {id_} {what}'


def hooks_for(id_):      # event -> what goes in its list
    def one(what): return {'type': 'command', 'command': line(id_, what)}
    def group(hook, match=None): return {**({'matcher': match} if match else {}), 'hooks': [hook]}
    def later(what): return {**one(what), 'async': True}
    return {
        'claude': lambda: {'UserPromptSubmit': group(later('work')), 'Notification': group(later('ask'), 'permission_prompt|elicitation_dialog'), 'Stop': group(later('done')), 'StopFailure': group(later('done'))},
        'codex': lambda: {'UserPromptSubmit': group(one('work')), 'PermissionRequest': group(one('ask')), 'Stop': group(one('done')), 'Interrupt': group(one('gone'))},
        'antigravity': lambda: {'PreInvocation': one('work'), 'PreToolUse': group(one('ask'), 'ask_question'), 'Stop': one('done')},
        'cursor': lambda: {'beforeSubmitPrompt': {'command': line(id_, 'work')}, 'stop': {'command': line(id_, 'done')}},
        'gemini': lambda: {'BeforeAgent': group(one('work')), 'Notification': group(one('ask')), 'AfterAgent': group(one('done'))},
    }[id_]()


def own_file(id_):
    if id_ == 'opencode': return OPENCODE.replace('FOLDER', json.dumps(str(NEWS)))
    def run(what, **more): return [{'type': 'command', **more, 'exec': '/bin/sh', 'args': [str(TELLER), 'copilot', what]}]
    return pretty({'version': 1, 'hooks': {'userPromptSubmitted': run('work'), 'notification': run('ask', matcher='permission_prompt|elicitation_dialog'), 'agentStop': run('done')}})


def pretty(x): return json.dumps(x, indent=2, ensure_ascii=False) + '\n'
def save(path, text, mode=None):      # written beside it and swapped in, so an app that reads its settings at this moment never sees half a file
    path = Path(os.path.realpath(path))      # a link to a dotfiles folder stays a link
    path.parent.mkdir(parents=True, exist_ok=True)
    new = path.with_name(path.name + '.norton-new')
    if mode is None: mode = path.stat().st_mode & 0o777 if path.exists() else 0o600
    try:
        with open(os.open(new, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, mode), 'w', encoding='utf-8', newline='\n') as f: f.write(text)
        os.chmod(new, mode)
        os.replace(new, path)
    finally: new.unlink(missing_ok=True)


def set_agent(id_, on):      # raises ValueError, and changes nothing, when it can't read the settings that are there
    a = AGENTS[id_]; file, name = a['file'], a['name']
    if on: save(TELLER, TELLER_TEXT, 0o755)      # in a folder of its own, so moving Norton's folder breaks nothing
    if a.get('own'):
        if on: save(file, own_file(id_))
        else: file.unlink(missing_ok=True)
        return
    bak = file.with_name(file.name + '.before-norton')
    try: was = file.read_bytes().decode('utf-8') if file.exists() else ''
    except UnicodeDecodeError: raise ValueError(f"{name}'s settings are not saved as UTF-8, so nothing was changed: {file}")
    if not on and not OURS.search(was): return      # he isn't in it
    try: all_ = json.loads(was) if was.strip() else {}
    except ValueError: raise ValueError(f"{name}'s settings can't be read, so nothing was changed: {file}")
    if not isinstance(all_, dict) or not isinstance(all_.get('hooks', {}), dict): raise ValueError(f"{name}'s settings look different than expected, so nothing was changed: {file}")
    before = copy.deepcopy(all_)
    if id_ == 'antigravity':      # there every hook has a name, so ours is one entry
        all_.pop('norton', None)
        if on: all_['norton'] = {e: [h] for e, h in hooks_for(id_).items()}
    else:
        hooks = all_.setdefault('hooks', {})
        for e in list(hooks):      # ours out first, so connecting twice never adds it twice
            if not isinstance(hooks[e], list) or not ours(hooks[e]): continue
            keep = []
            for g in hooks[e]:
                if not ours(g): keep.append(g)
                elif isinstance(g, dict) and isinstance(g.get('hooks'), list):
                    yours = [h for h in g['hooks'] if not ours(h)]
                    if yours: keep.append({**g, 'hooks': yours})
            if keep: hooks[e] = keep
            else: del hooks[e]
        if on:
            mine = hooks_for(id_)
            if any(not isinstance(hooks.get(e, []), list) for e in mine): raise ValueError(f"{name}'s settings look different than expected, so nothing was changed: {file}")
            for e, h in mine.items(): hooks.setdefault(e, []).append(h)
            if id_ == 'cursor': all_.setdefault('version', 1)
        elif not hooks: del all_['hooks']
    if all_ == before: return
    if not on and not [k for k in all_ if k != 'version'] and not bak.exists(): file.unlink(); return      # we made this file, and nothing else is in it
    if on and was and not OURS.search(was): shutil.copy2(file, bak)
    save(file, pretty(all_))
    if not on and bak.exists():      # when it is as it was, the copy can go
        try:
            if json.loads(bak.read_text('utf-8')) == all_: bak.unlink()
        except ValueError: pass


class News:
    """What the other AI apps are doing. Each writes one word, work, ask, done or gone, to a file of its own. He looks twice a second."""
    # ponytail: one file for each app, so two sessions of the same app share one state. A file for each session would tell them apart.
    def __init__(self, after, folder=NEWS, now=time.time): self.doing, self.after, self.folder, self.now, self.start = {}, after, folder, now, now()
    def read(self):      # the ids that have something new
        new = []
        for f in sorted(Path(self.folder).glob('*.txt')):
            id_ = f.stem.lower(); a = self.doing.get(id_)
            try:
                at = f.stat().st_mtime
                if at <= self.start or (a and a['at'] == at) or not re.fullmatch(r'[a-z0-9 ._-]{1,24}', id_): continue
                with open(f, encoding='utf-8', errors='replace') as t: what = t.read(20).strip()
            except OSError: continue
            if what not in ('work', 'ask', 'done', 'gone'): continue      # or it is being written right now: next time
            a = self.doing.setdefault(id_, dict(what='', since=at, at=at, tell=False))
            long = a['what'] == 'ask' or (a['what'] == 'work' and at - a['since'] >= self.after)      # a quick answer you were waiting for is not news
            if what == 'work' and a['what'] not in ('work', 'ask'): a['since'] = at
            a.update(what=what, at=at, tell=what == 'ask' or (what == 'done' and long)); new.append(id_)
        return new
    def busy(self):      # who waits for you, or who is working: (state, names)
        for what, state, minutes in ('ask', 'agentAsk', 10), ('work', 'agentWork', 120):
            ids = sorted(i for i, a in self.doing.items() if a['what'] == what and self.now() - a['at'] < 60 * minutes)
            if ids: return state, ', '.join(map(name_of, ids))
def name_of(id_): return AGENTS[id_]['name'] if id_ in AGENTS else id_.title()


def main(args):
    if not args:
        for id_ in AGENTS: print(f"{id_:<12} {'connected' if connected(id_) else 'on this computer, not connected' if found(id_) else 'not found'}")
        return 0
    if len(args) != 2 or args[0] not in ('--connect', '--remove'): print(__doc__); return 2
    on, bad = args[0] == '--connect', 0
    for id_ in [i for i in AGENTS if found(i)] if args[1] == 'all' else [args[1].lower()]:
        if id_ not in AGENTS: print(f"I don't know {id_}. I know: {', '.join(AGENTS)}"); bad = 1; continue
        try: set_agent(id_, on); print(f"{AGENTS[id_]['name']}: {'connected. ' + AGENTS[id_]['note'] if on else 'disconnected'}")
        except (ValueError, OSError) as e: print(e); bad = 1
    return bad


if __name__ == '__main__': sys.exit(main(sys.argv[1:]))
