"""Checks what can be checked without a screen: python3 test_cat.py. Uses pretend windows, a pretend clock and a pretend home folder."""
import json
import os
import random
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
box = os.environ.get('NORTON_TEST') or tempfile.mkdtemp(prefix='norton test ')      # with a space in it, on purpose. The helpers of test_long share it
os.environ.update(NORTON_TEST=box, HOME=box, USERPROFILE=box, XDG_DATA_HOME=box + '/data', XDG_CONFIG_HOME=box + '/config')
import agents      # noqa: E402
import calls      # noqa: E402
import ears      # noqa: E402
from cat import Bag, Cat, Perch, Room, read_design, read_wear, step      # noqa: E402
from desk import AWAY, seen_edges      # noqa: E402

HTML = (HERE.parent / 'norton.html').read_text('utf-8')
D = read_design(HTML)
clock = [1000.0]


def screen(id_, l, t, r, b, main=False, full=False, panel=40): return Room(id=id_, main=main, full=full, left=l, top=t, right=r, bottom=b - panel, all=(l, t, r, b))


class Desk:
    def __init__(self, rooms): self.screens, self.wins, self.m, self.blind, self.quiet, self.down = rooms, {}, (-5000, -5000), False, 0.0, False      # wins: id -> rect, front first
    def rooms(self, look): return [Room(**{**vars(r), 'full': r.full and look}) for r in self.screens]
    def perches(self, under, above, every):
        out, front = [], []
        for id_, r in self.wins.items(): out += [Perch(window=id_, left=a, right=b, top=r[1]) for a, b in seen_edges(r, front, self.screens, 220, under, above)]; front.append(r)
        return out
    def top_of(self, id_): return self.wins.get(id_)
    def at(self, x, y): return next((i for i, r in self.wins.items() if r[0] <= x < r[2] and r[1] <= y < r[3]), 0)
    def mouse(self): return self.m
    def pressed(self): return self.down
    def idle(self): return self.quiet


class View:
    volume = 15
    def __init__(self): self.on, self.shown, self.heard, self.saw = False, None, [], set()
    def cat_visible(self): return self.on
    def show_cat(self, on): self.on = on
    def frame(self, i, flip, wide, gaze, eyes): self.shown = i
    def sound(self, kind): self.heard.append(kind); return 0.7
    def open_wear(self, id_): return read_wear(HTML, id_)[0]['clip']
    def put_on(self, id_): self.cat.wears(id_, read_wear(HTML, id_)[0] if id_ != 'none' else None)
    def wear_ready(self): return True
    def news(self): return self.cat.news
    def cloud(self):
        if hasattr(self, 'cat'): self.saw.add(self.cat.state()); assert all(b in D['button'] for b in self.cat.buttons())
    def cloud_hover(self): return False
    def fish_box(self): return 44, 44
    def place(self): c = self.cat; assert all(isinstance(n, (int, float)) and abs(n) < 1e5 for n in (c.x, c.y, c.lx, c.ly)), (c.x, c.y)
    def __getattr__(self, k):
        if k in ('through', 'hush', 'keep_costume', 'load_wear', 'end_film', 'start_film', 'hide_drawing', 'film', 'bite', 'show_fish', 'place_fish', 'show_sling', 'place_sling', 'band', 'show_ball', 'place_ball'): return lambda *a: None
        raise AttributeError(k)


def new(rooms=None, seed=1, **does):
    desk, view = Desk(rooms or [screen('a', 0, 0, 1920, 1080, True)]), View()
    d = json.loads(json.dumps({**D, 'built': {k: v for k, v in D['built'].items() if k not in ('sheet', 'eyes', 'gaze')}})); d['built'].update(eyes=[1, 1], gaze=dict(at=D['built']['gaze']['at'])); d['does'].update(does)
    c = view.cat = Cat(d, desk, view, 2, costumes=D['costume'], seed=seed, clock=lambda: clock[0]); c.show_cat()
    return c, desk, view
def run(c, seconds, until=None, each=None):
    end = clock[0] + seconds
    while clock[0] < end:
        clock[0] += max(0.016, c.beat / 1000); c.tick()
        if each: each()
        if until and until(): return True
    return not until
def go(c, *steps): c.set_plan(*steps); assert run(c, 60, lambda: not c.act and not c.plan), f'never finished {steps}: {c.act}'
def quiet(c): c.go.restMin = c.go.restMax = 1e6; c.until = 1e12; c.zoom_at = c.meow_at = c.pounce_at = 1e12


def test_walls():
    c, desk, _ = new(); quiet(c); poses = set()
    c.start_wall(True); assert run(c, 90, lambda: not c.act and not c.plan and not c.side, lambda: poses.add(c.pose))
    assert {'mount', 'climb', 'over', 'ceil', 'hang', 'drop', 'jump'} <= poses, poses; assert c.y == 1040
def test_windows():
    c, desk, view = new(); quiet(c); desk.wins = {7: (500, 500, 1200, 900), 8: (900, 300, 1700, 800)}; run(c, 1)
    assert [(p.window, p.left, p.right) for p in c.perches()] == [(7, 500, 1200), (8, 900, 1700)]
    go(c, step('hop', perch=c.perches()[0])); assert (c.on, c.y) == (7, 500)
    x = c.x; desk.wins[7] = (560, 450, 1260, 850); run(c, 0.5); assert (c.x, c.y) == (x + 60, 450), 'he rides along'
    run(c, 5); assert c.start_wall(); poses = set(); run(c, 60, lambda: not c.act and not c.plan, lambda: poses.add(c.pose)); assert {'pull', 'climb', 'cling'} <= poses, poses
    c.stand_on(c.perches()[0]); del desk.wins[7]; run(c, 20, lambda: c.y == 1040 and not c.act); assert c.y == 1040 and c.on == 0 and 'hiss' in view.heard
def test_edges():
    r = [screen('a', 0, 0, 1000, 1000)]
    assert seen_edges((100, 300, 900, 800), [(300, 200, 500, 400)], r, 100, 90, 60) == [[100, 300], [500, 900]]
    assert seen_edges((100, 300, 900, 800), [(50, 200, 950, 400)], r, 100, 90, 60) == [] and seen_edges((100, 20, 900, 800), [], r, 100, 90, 60) == []
    two = r + [screen('b', 1000, 0, 2000, 1000)]; assert seen_edges((600, 300, 1400, 800), [], two, 100, 90, 60) == [[600, 1400]]
def test_hand():
    c, desk, view = new(); quiet(c); run(c, 1)
    c.tap(); assert c.open and c.state() == 'deaf' and 'talk' in c.buttons(); c.calls = False; assert c.state() == 'idle' and 'talk' not in c.buttons(); c.calls = True; run(c, 14); assert not c.open
    c.pick_up(900, 300); run(c, 0.5); c.carry(700, 200); run(c, 0.5); assert c.pose == 'held' and abs(c.x - 700) < 1; c.let_go(); run(c, 10, lambda: not c.act and not c.plan); assert c.y == 1040
    n = [0]
    def stroke(): n[0] += 1; desk.m = (c.x + (14 if n[0] // 8 % 2 else -14), c.y - 40)
    assert run(c, 10, lambda: c.pose == 'purr', stroke), 'he purrs when you stroke him'
def test_treat():
    c, desk, view = new(); quiet(c); desk.wins = {7: (300, 500, 900, 900)}; run(c, 1); c.new_treat(); assert c.treat and c.state() == 'treat'
    c.take_fish(); c.move_fish(600, 300); run(c, 1); c.drop_fish(); assert run(c, 60, lambda: not c.treat); assert 'crunch' in view.heard and c.on == 7, 'he went up to eat it'
def test_ball():
    c, desk, _ = new(); quiet(c); run(c, 1); c.start_game(); run(c, 2); g = c.game; assert g.rise == 1 and g.ball.is_ in ('flies', 'lies')
    c.grab_ball(); c.drag_ball(g.x, g.floor - c.pouch); assert g.ball.is_ == 'loaded'; c.drag_ball(g.x + 60, g.floor - c.pouch + 40); run(c, 1); assert c.pose == 'stalk'
    c.drop_ball(); assert g.ball.shot and g.ball.vx < 0; poses = set(); run(c, 30, lambda: g.ball.hits >= 4, lambda: poses.add(c.pose)); assert g.ball.hits >= 4 and {'run', 'play'} <= poses, (g.ball, poses)
    c.stop_game(); run(c, 2); assert c.game is None
def test_costumes():
    c, _, view = new(); quiet(c); run(c, 1)
    for id_ in [*D['costume'], 'none']:
        c.start_costume(id_); seen = set(); assert run(c, 60, lambda: not c.dressing, lambda: seen.add(c.act.do if c.act else '')); assert c.wear == id_ and 'dress' in seen, (id_, seen); run(c, 1); assert 0 < c.x < 1920
        for name, p in D['pose'].items(): c.show_frame(name, name, 0.99)
    for id_, falls in ('astronaut', 'float'), ('jetpack', 'hover'), ('knight', ''): view.put_on(id_); assert c.drop_kind() == falls; c.pick_up(900, 100); run(c, 0.5); c.let_go(); seen = set(); run(c, 20, lambda: not c.act and not c.plan, lambda: seen.add(c.pose)); assert 'hero' in seen and c.y == 1040, (id_, seen)
    view.put_on('none'); c.start_costume('knight'); run(c, 0.3); c.set_mood('starting'); run(c, 1); assert c.wear == 'knight', 'a call interrupts the show'
def test_call():
    c, _, view = new(); quiet(c); run(c, 1); c.set_mood('starting'); run(c, 3); assert c.gear == 1; c.set_mood('live'); assert c.open and c.buttons() == ['mute', 'open', 'end']
    c.set_voice(0.2); assert c.state() == 'talking'; run(c, 1); assert c.pose == 'call'; c.set_mood('muted'); run(c, 1); assert c.mic == 1 and c.pose == 'muted'; c.set_mood('idle'); run(c, 3); assert c.gear == 0
    c.set_mood('failed'); assert c.buttons() == ['retry']; run(c, 14); assert c.mood == 'idle'
def test_screens():
    c, desk, _ = new(); quiet(c); run(c, 1); desk.screens.append(screen('b', 1920, -200, 3840, 880)); c.go.restMin = c.go.restMax = 2; c.until = 0; been = set(); run(c, 240, lambda: c.tour is None and been == {'a', 'b'}, lambda: been.add(c.area().id)); assert been == {'a', 'b'}
    c.zoom_until = -1e9; c.stop_plan(1e6); c.tired = False; c.move_to(c.rooms[1]); run(c, 1); desk.screens.pop(); run(c, 20, lambda: c.y == 1040 and not c.act and not c.plan); assert c.y == 1040 and 0 < c.x < 1920
    desk.screens[0].full = True; run(c, 2); assert not c.visible(); desk.screens[0].full = False; run(c, 2); assert c.visible()
def test_follow():
    c, desk, _ = new(); quiet(c); desk.wins = {7: (400, 400, 1200, 900)}; run(c, 1); c.set_follow(True); at = set()
    for m in (800, 380), (1500, 1020), (1215, 640), (1900, 500), (900, 15), (200, 1030): desk.m = m; run(c, 25, each=lambda: at.add(c.place()[0]))
    assert {'top', 'floor', 'side', 'wall', 'ceiling'} <= at, at
    desk.blind = True; c.set_follow(False); c.set_follow(True); assert not c.follow and 'follow' not in c.buttons(), 'under Wayland he does not promise it'
def test_away():
    c, desk, _ = new(); quiet(c); desk.quiet = 500.0; run(c, 5); assert c.away and c.pose == 'nap'; desk.quiet = 0.1; assert run(c, 20, lambda: not c.away)
def live(seed):
    """Hours of him on his own, with windows, screens, your hand and calls coming and going at random. He may never crash or get lost."""
    poses = set()
    rnd = random.Random(seed); rooms = [screen('a', 0, 0, 1920, 1080, True)] + ([screen('b', 1920, rnd.choice([0, 200, -300]), 3200, 1024)] if seed % 3 == 1 else [screen('b', 200, 1080, 1800, 2000)] if seed % 3 == 2 else [])
    c, desk, view = new(rooms, seed, meows='some'); c.resize(rnd.choice([1, 2, 3])); lost = [0]
    def each():
        poses.add(c.pose); x, y = c.x + c.lx, c.y + c.ly
        inside = any(r.all[0] - 5 <= x <= r.all[2] + 5 and r.all[1] - 5 <= y <= r.all[3] + 5 for r in desk.screens); lost[0] = 0 if inside or c.dressing or c.test_busy() else lost[0] + 1; assert lost[0] < 400, f'lost at {x},{y} {c.act}'
    for _ in range(500):
        do = rnd.randrange(16)
        if do < 3 and len(desk.wins) < 5: x, y = rnd.randrange(-100, 1500), rnd.randrange(60, 800); desk.wins = {rnd.randrange(1, 99): (x, y, x + rnd.randrange(250, 900), y + rnd.randrange(100, 700)), **desk.wins}
        elif do == 3 and desk.wins: del desk.wins[rnd.choice(list(desk.wins))]
        elif do == 4 and desk.wins: i = c.on if c.on in desk.wins else rnd.choice(list(desk.wins)); l, t, r, b = desk.wins[i]; dx, dy = rnd.randrange(-90, 90), rnd.randrange(-90, 90); desk.wins[i] = (l + dx, t + dy, r + dx, b + dy)
        elif do < 8: desk.m = (c.x + rnd.randrange(-200, 200), c.y + rnd.randrange(-150, 20)); desk.quiet = rnd.choice([0.1, 3, 400])
        elif do == 8: c.tap(rnd.random() < 0.3)
        elif do == 9 and not c.dressing: c.pick_up(c.x, c.y); run(c, 0.4, each=each); c.carry(rnd.randrange(0, 1900), rnd.randrange(0, 1000)); run(c, 0.4, each=each); c.let_go()
        elif do == 10: c.new_treat(); run(c, 1, each=each); c.take_fish(); c.treat and c.move_fish(rnd.randrange(50, 1800), rnd.randrange(50, 1000)); c.drop_fish()
        elif do == 11: c.start_game(); run(c, 1.5, each=each); g = c.game; g and (c.grab_ball(), c.drag_ball(g.x, g.floor - c.pouch), c.drag_ball(g.x + rnd.randrange(-90, 90), g.floor - 20), c.drop_ball())
        elif do == 12: c.set_mood(rnd.choice(['starting', 'live', 'muted', 'failed'])); run(c, 3, each=each); c.set_mood('idle')
        elif do == 13: rnd.choice([c.start_zoomies, c.go_climbing])()
        elif do == 14: c.start_costume(rnd.choice(['none', *D['costume']]))
        elif do == 15 and len(desk.screens) > 1 and rnd.random() < 0.3: desk.screens.pop()
        run(c, rnd.uniform(0.2, 25), each=each)
    return poses
def test_long():
    from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor(max(1, min(6, (os.cpu_count() or 2) - 1))) as p: poses = set().union(*p.map(live, range(12)))
    assert set(D['pose']) - poses <= {'heldcall', 'heldmuted'}, f'never seen: {set(D["pose"]) - poses}'
def test_design():
    for bad in HTML.replace('id="norton-data"', 'id="x"'), HTML.replace('#1C0B1B', 'red'):
        try: read_design(bad)
        except ValueError: continue
        assert False, 'a broken page was accepted'
def test_wake():
    say = lambda t, c=0.9: {'result': [{'word': w, 'conf': c} for w in t.split()]}      # noqa: E731
    P = ['okay claude', 'hey claude']; yes = lambda t, c=0.9: ears.wake(say(t, c), P, 0.6) is not None      # noqa: E731
    assert yes('okay claude') and yes('hey claude') and yes('okay claude [unk] [unk]')
    assert not any(map(yes, ('okay google', 'asked claude', 'claude', 'okay claudia', '[unk] okay claude', 'okay', 'okay claude hey', ''))) and not yes('okay claude', 0.4)
def test_calls():
    assert calls.is_app('claude-desktop', ['claude']) and calls.is_app('Claude', ['claude']) and not calls.is_app('norton-claudette', ['claude']) and not calls.is_app('Firefox', ['claude'])
    ps = (HERE.parent / 'okay-claude.ps1').read_text('utf-8')      # both versions look for the same names
    for a in calls.VOICE.values():
        for n in a['start'] + a['end'] + a['live'] + a['mute'] + a['audio']: assert f"'{n}'" in ps, n
def test_agents():
    home = Path(box); yours = {'theme': 'dark — ü', 'hooks': {'Stop': [{'hooks': [{'type': 'command', 'command': 'say hi'}]}], 'Other': []}}
    for id_, a in agents.AGENTS.items():
        for f in a['found']: (f.parent if f.suffix else f).mkdir(parents=True, exist_ok=True)
        if a.get('own'): agents.set_agent(id_, True); assert agents.connected(id_); agents.set_agent(id_, False); assert not a['file'].exists(); continue
        for was in None, yours:
            if was: a['file'].parent.mkdir(parents=True, exist_ok=True); a['file'].write_text(json.dumps(was), 'utf-8')
            agents.set_agent(id_, True); once = a['file'].read_text('utf-8'); agents.set_agent(id_, True); assert a['file'].read_text('utf-8') == once and agents.connected(id_), id_
            if was: assert 'say hi' in once
            agents.set_agent(id_, False); assert not agents.connected(id_)
            left = json.loads(a['file'].read_text('utf-8')) if a['file'].exists() else None
            if left and id_ == 'cursor': left.pop('version', None)
            assert left == was, (id_, left)
        for bad in '{oops', '[1]', '{"hooks": 5}', '{"hooks": {"Stop": 5, "stop": 5, "AfterAgent": 5}}':
            a['file'].write_text(bad)
            try: agents.set_agent(id_, True)
            except ValueError: assert a['file'].read_text() == bad
            else: assert id_ == 'antigravity' and 'norton' in json.loads(a['file'].read_text())
        a['file'].unlink()
    sh = shutil.which('sh')
    if sh:
        agents.save(agents.TELLER, agents.TELLER_TEXT, 0o755); n = agents.News(20, now=lambda: 0); t = Path(agents.NEWS)
        def tell(id_, what, at): assert subprocess.run([sh, str(agents.TELLER), id_, what], capture_output=True, text=True).stdout.strip() == '{}'; f = t / f'{id_}.txt'; f.exists() and os.utime(f, (at, at)); n.read()
        tell('codex', 'work', 10); assert n.busy() == ('agentWork', 'Codex'); tell('codex', 'done', 15); assert not n.doing['codex']['tell']; tell('codex', 'work', 20); tell('codex', 'done', 60); assert n.doing['codex']['tell']
        tell('codex', 'ask', 70); assert n.busy() == ('agentAsk', 'Codex'); tell('../evil', 'work', 80); assert not (t.parent / 'evil.txt').exists()
    assert home.exists()
def test_sound():
    from importlib import import_module
    sys.modules.setdefault('fcntl', Bag()); softer = import_module('norton').softer
    for f in (HERE.parent / 'sounds').glob('*.wav'): b, long = softer(f.read_bytes(), 0.1); assert 0 < long < 20 and b[:4] == b'RIFF' and len(b) > 100


if __name__ == '__main__':
    only, bad = sys.argv[1:], 0
    for name, f in list(globals().items()):
        if not name.startswith('test_') or (only and name[5:] not in only): continue
        t = time.time()
        try: f(); print(f'ok    {name[5:]}  {time.time() - t:.1f} s', flush=True)
        except Exception:
            import traceback; bad += 1; print(f'FAIL  {name[5:]}'); traceback.print_exc()
    shutil.rmtree(box, ignore_errors=True); print(f'{bad} FAILED' if bad else 'ALL PASSED'); sys.exit(bool(bad))
