"""What Norton does: his plans, steps and moods. The Linux twin of the behaviour part of ../okay-claude.ps1.

Nothing here knows about Linux, GTK or the screen. It asks a desk where windows and the mouse are, and tells a
view what to draw, so test_cat.py can run all of it on pretend windows. Every length is in design pixels
(screen pixels divided by the display scale) and every time is in seconds.
"""
import math
import random
import re
import time

STANCE = dict(sit=False, call=False, muted=False, play=False, wash=False, nap=False, purr=False,        # poses he sits in: False
              stalk=True, eat=True, walk=True, run=True, lick=True, stretch=True, scare=True, hero=False)            # poses he stands in: True
AIR = ('hop', 'fall', 'let')
PULL = 2600      # gravity, px a second a second: a big leap takes about a second
NEVER = -1e9


class Bag:
    """Something with a few named values. One that was never set is None."""
    def __init__(self, **k): self.__dict__.update(k)
    def __getattr__(self, k):
        if k.startswith('__'): raise AttributeError(k)
        return None
    def __repr__(self): return repr(self.__dict__)


class Room(Bag): """One screen: id, main, full, left, top, right, bottom (without its panels) and all (with them)."""
class Perch(Bag): """A stretch of a window's top edge that can be seen: window, left, right, top."""


def step(do, **k): return Bag(do=do, **k)
def pose(name, s, **k): return step('pose', pose=name, s=s, **k)
def sign(n): return (n > 0) - (n < 0)
def clamp(n, low, high): return max(low, min(high, n))


class Cat:
    def __init__(self, design, desk, view, px_size, wear='none', costumes=(), calm=False, seed=None, clock=time.monotonic):
        design['pose'].setdefault('hero', dict(frames=14, ms=620))      # he shows off a costume. Only costumes have drawings for it
        self.D, self.does, self.go = design, Bag(**design['does']), Bag(**design['motion'])
        self.desk, self.view, self.calm, self.clock = desk, view, calm, clock
        self.rnd = random.Random(seed)
        self.plain = self.built = design['built']
        self.wear, self.costumes = wear, costumes
        self.cycle = {n: 600 if p.get('stride') else p.get('ms', 600) for n, p in design['pose'].items()}
        at = self.plain['at']
        self.has_gear, self.has_held, self.has_treat = 'call' in at, 'held' in at, 'eat' in at and bool(design['icon'].get('fish'))
        toy = design.get('toy') or {}
        self.has_game = bool(toy.get('ball') and toy.get('sling') and 'playing' in design['state'] and 'stalk' in at and not calm)
        now = self.clock()
        self.plan, self.act, self.on, self.win, self.tour = [], None, 0, None, None
        self.flip = self.up = self.busy = self.through = self.drag = self.still = self.follow = self.nap = False
        self.pose, self.pose_at, self.pin, self.side, self.wall, self.shown = '', now, (0, 0), '', 1, None
        self.until, self.rise_at, self.turn_at, self.turn_to, self.paces = now + 6, None, None, False, 0.0
        self.aim, self.aim_at = None, NEVER
        self.swing = self.spin = self.gear = self.mic = self.pulled = self.grip = self.held_x = 0.0
        self.hand = self.from0 = (0, 0)
        self.hidden = self.covered = self.talking = self.open = self.away = self.tired = self.corner = self.watch = False
        self.mood, self.phrase, self.mouth, self.heard_at, self.close_at = 'idle', False, 0, NEVER, None
        self.last, self.mouse, self.mouse_at, self.mouse_speed = now, (-1e6, -1e6), NEVER, 0
        self.wide, self.wide_until, self.play_after, self.zoom_until = 0, NEVER, now + 3, NEVER
        self.zoom_at, self.look_at, self.scared_at = now + 60 * self.go.zoomEvery * (0.5 + self.rnd.random()), NEVER, NEVER
        self.awake, self.was_mouse, self.typed, self.key_at, self.pounce_at = 0, (0, 0), 0, NEVER, now + 20
        self.treat, self.game, self.pet_at, self.strokes, self.stroke_x, self.stroke_w = None, None, NEVER, 0, 0.0, 0
        self.dressing, self.far_at, self.look, self.news, self.beat = None, None, (0, 0), None, 100
        self.late, self.calls = None, True      # late: a costume he puts on as soon as it is read. calls: voice calls are on in his menu
        self.meow_at = now + self.meow_gap()
        self.rooms = self.read_rooms()
        main = next((r for r in self.rooms if r.main), self.rooms[0])
        self.lx, self.ly, self.x, self.y = 0.0, 0.0, main.right, main.bottom
        self.set_sizes(px_size)
        self.set_lean(0, -self.mid)
        self.x = main.right - 72 * self.size
        self.from_, self.to = self.ground(main)

    # ---- small things
    def dice(self, low, high=None):      # a whole number, low included, high not
        if high is None: low, high = 0, low
        return self.rnd.randrange(int(low), max(int(low) + 1, int(high)))
    def luck(self, percent): return self.rnd.random() * 100 < percent
    def on_if(self, name): return getattr(self.does, name) is not False      # a habit an older norton.html doesn't know yet is on
    def visible(self): return self.view.cat_visible()
    def sound(self, kind): return self.view.sound(kind) if self.mood == 'idle' and self.visible() else 0
    def doing(self, *names): return bool(self.act and self.act.do in names)
    def test_busy(self): return self.doing('hop', 'fall', 'let', 'bend')      # in the air or half-way round a corner: he has to finish that first

    def set_sizes(self, size):      # everything that depends on how big he is. size: design px for each of his own pixels
        self.size = size
        self.half = (48 if self.wear == 'none' else 58) * size
        self.mid, self.reach, self.turn = 23 * size, 26 * size, 33 * size      # from his feet to his middle. How far from a corner he goes round it. From his feet to his feet when he turns over
        self.body, self.tall = 40 * size, 46 * size
        self.edge = self.body * 0.6      # how near he walks to the end of a ledge
        self.rim = 36 * size      # how near his middle comes to the end of the screen, so that nothing he wears is ever cut off
        self.scruff, self.neck, self.held_mid = (46 if self.has_held else 25) * size, 25 * size, 12 * size
        self.ball_r, self.pouch, self.pull_max = 7 * size, 40 * size, 52 * size

    # ---- the screens. Where two touch there is no wall: he goes through.
    def read_rooms(self):
        all_ = self.desk.rooms(bool(self.does.hideFullScreen))
        if not any(r.main for r in all_) and all_: all_[0].main = True
        return [r for r in all_ if r.main or self.on_if('roam')]
    def room_at(self, x, y):
        def far(r): a = r.all; return max(0, a[0] - x, x - a[2]) ** 2 + max(0, a[1] - y, y - a[3]) ** 2
        return min(self.rooms, key=far)
    def area(self): return self.rooms[0] if len(self.rooms) == 1 else self.room_at(self.x + self.lx, self.y + self.ly)
    def touches(self, a, b):      # how screen b lies against screen a: 1 right, -1 left, 2 below, -2 above, 0 not touching
        p, q = a.all, b.all
        wide, high = min(p[2], q[2]) - max(p[0], q[0]), min(p[3], q[3]) - max(p[1], q[1])
        if high > self.tall and abs(wide) < 0.3 * min(a.right - a.left, b.right - b.left): return 1 if p[0] + p[2] < q[0] + q[2] else -1
        if wide > 2 * self.body and abs(high) < 0.3 * min(a.bottom - a.top, b.bottom - b.top): return 2 if p[1] + p[3] < q[1] + q[3] else -2
        return 0
    def open_sides(self, r): return [self.touches(r, q) for q in self.rooms if q.id != r.id]
    def walls(self, r): o = self.open_sides(r); return [w for w in (1, -1) if w not in o]
    def others(self): here = self.area().id; return [r for r in self.rooms if r.id != here and not r.full]
    def floor_of(self, r):      # how far he can walk without a step: on over every next screen whose floor is as high
        l, t, seen, on = r.left, r.right, {r.id}, True
        while on:
            on = False
            for q in self.rooms:
                if q.id not in seen and not q.full and abs(q.bottom - r.bottom) < 2 and (abs(q.left - t) < 2 or abs(q.right - l) < 2):
                    l, t, on = min(l, q.left), max(t, q.right), True
                    seen.add(q.id)
        return l, t
    def ground(self, r): l, t = self.floor_of(r); by = self.rim - self.edge * 0.6; return l + by, t - by      # the part of it where all of him stays on the screen
    def ends(self, p):      # the same for the top of a window that reaches the end of the screen
        r = self.area(); w = self.walls(r); by = self.rim - self.edge * 0.6
        l = max(p.left, r.left + by) if -1 in w else p.left
        t = min(p.right, r.right - by) if 1 in w else p.right
        return (l, t) if t >= l else ((l + t) / 2,) * 2
    def perches(self): return self.desk.perches(self.tall, 60, self.on_if('roam')) if not self.calm else []
    def here(self):      # the ones on his own screen
        r = self.area()
        return [p for p in self.perches() if r.top <= p.top <= r.bottom and min(p.right, r.right) - max(p.left, r.left) > 2 * self.edge]

    # ---- drawing
    def show_frame(self, name, key, part):
        if key not in self.built['at']: name = key = 'sit'      # the ship has no drawings of him showing off
        n = self.D['pose'][name]['frames']
        f = int(clamp(part, 0.0, 0.999) * n)
        i = self.built['at'][key] + f
        see = self.look if key in ('sit', 'sit-o', 'play') else (0, 0)
        eyes, gaze = None, 0
        if (see[0] or see[1] or (self.wide and self.wear != 'none')) and '-s' not in key:
            at = (self.plain.get('gaze') or {}).get('at') if self.wear == 'none' else self.built.get('eyes')
            row = (at or {}).get(name)
            eyes = row[f] if row and f < len(row) else None
            if eyes and len(eyes) == 3: gaze = (see[1] + 1) * 3 + see[0] * (-1 if self.flip else 1) + 2
            else: eyes = None
        pins = self.built['pin'][name]
        pin = tuple(pins[f] if len(pins) > 1 else pins[0])
        shown = (i, self.flip, self.wide, gaze, pin, self.wear, self.size)
        if shown == self.shown: return
        moved = pin != self.pin
        self.shown, self.pose, self.pin = shown, name, pin
        self.view.frame(i, self.flip, self.wide, gaze, eyes)
        if moved: self.moved()
    def moved(self): self.view.place()
    def picture(self, name, shut=False, mouth=False, part=-1):      # without a part it goes round and round, and he sits down or gets up first when he has to
        now = self.clock()
        if part < 0 and name in STANCE and STANCE[name] != self.up:
            if self.rise_at is None: self.rise_at = now
            p = (now - self.rise_at) * 1000 / self.cycle['rise']
            if p < 1 and name != 'scare' and not self.calm:
                self.set_beat(16); self.show_frame('rise', 'rise', p if STANCE[name] else 1 - p); return
            self.up = STANCE[name]
        self.rise_at = None
        if name != self.pose: self.pose_at = now
        key = name
        if name in ('sit', 'call', 'muted') and (shut or mouth): key = name + '-' + ('s' if shut else '') + ('o' if mouth else '')
        self.show_frame(name, key, 0 if self.calm else part if part >= 0 else (now - self.pose_at) * 1000 / self.cycle[name] % 1)
    def step_gear(self, dt):      # his headphones: on for a call, off after it. The microphone goes up when you mute. True while one of them moves.
        on, up = self.mood in ('starting', 'live', 'muted'), int(self.mood == 'muted')
        if not self.has_gear or (not on and self.gear <= 0): return False
        if self.calm: self.gear, self.mic = int(on), up; return False
        if self.up: self.picture('sit'); return True      # first he sits down
        if (self.gear >= 1 or self.mic > 0) and self.mic != up:
            self.mic = clamp(self.mic + (1 if up else -1) * dt * 1000 / self.cycle['mic'], 0.0, 1.0)
            self.set_beat(16); self.show_frame('mic', 'mic', self.mic); return True
        if self.gear != int(on):
            self.gear = clamp(self.gear + (1 if on else -1.5) * dt * 1000 / self.cycle['phones'], 0.0, 1.0)
            self.set_beat(16); self.show_frame('phones', 'phones', self.gear); return True
        return False
    def seat(self, plain):      # the same pose, with his headphones on
        if self.gear < 1: return plain
        muted = self.mood == 'muted'
        return ('heldmuted' if muted else 'heldcall') if plain == 'held' else ('muted' if muted else 'call')
    def get_up(self):
        if not self.up: self.picture('walk')
        return self.up
    def face(self, left):      # True once he faces that way. He turns round, he doesn't flip over like a card.
        left = bool(left)
        if self.calm: self.flip = left; return True
        if self.turn_at is None:
            if self.flip == left: return True
            self.turn_at, self.turn_to = self.clock(), left
        name = 'turn' if self.up else 'swivel'
        p = (self.clock() - self.turn_at) * 1000 / self.cycle[name]
        self.set_beat(16)
        if p >= 1: self.flip = self.turn_to
        if p >= 2: self.turn_at = None; return self.flip == left
        self.show_frame(name, name, p if p < 1 else 2 - p)
        return False
    def step_paces(self, name, far):      # his feet follow the ground he covers, so they never slide
        self.paces = (self.paces + far / (self.D['pose'][name]['stride'] * self.size)) % 1
        self.picture(name, part=self.paces)
    def speed(self, s, top, left, dt):      # he gathers speed, and slows down before he stops
        a = top / 0.22
        s.v = min((s.v or 0.0) + a * dt, top, max(top * 0.2, math.sqrt(2 * a * max(0.0, left))))
        return s.v
    def pace(self, name): return clamp(self.cycle[name] / self.D['pose'][name]['frames'], 16.0, 200.0)      # how often he needs a new drawing, in ms
    def set_beat(self, ms): self.beat = 16 if self.game and self.game.fast else ms      # a resting cat costs almost nothing
    def set_through(self, on):
        on = bool(on)
        if on != self.through: self.through = on; self.view.through(on)
    def show_cat(self):      # hidden by you, or a full-screen film: he goes away. During a call he always shows.
        show = self.mood != 'idle' or not (self.hidden or self.covered)
        if show and not self.visible(): self.view.show_cat(True); self.moved()
        elif not show and self.visible(): self.remove_treat(); self.stop_game(True); self.set_cloud(False); self.view.show_cat(False)

    # ---- the cloud over his head, and his mood
    def set_cloud(self, open_, seconds=0):
        if not open_ and self.mood == 'failed': self.mood = 'idle'; self.until = self.clock() + 8      # you have seen it: back to normal
        if not open_: self.news = None
        self.open, self.close_at = bool(open_), self.clock() + seconds if seconds else None
        self.view.cloud()
        self.moved()
    def cloud_shown(self): return self.open or self.mood in ('live', 'muted')
    def state(self):
        if self.mood == 'live': return 'folded' if not self.open else 'talking' if self.talking else 'listening'
        if self.mood == 'muted': return 'foldedMuted' if not self.open else 'mutedTalking' if self.talking else 'muted'
        if self.mood != 'idle': return self.mood
        n = self.view.news()
        if n: return n.state
        if self.treat and 'treat' in self.D['state']: return 'treat'
        if self.game and not self.game.over: return 'playing'
        if self.follow and 'following' in self.D['state']: return 'following'
        return 'idle' if self.phrase or not self.calls else 'deaf'
    def buttons(self):      # the ones that make sense now
        hide = {'see': not (self.news and self.news.app), 'follow': self.calm or self.desk.blind, 'treat': not self.has_treat, 'play': not self.has_game, 'talk': not self.calls, 'retry': not self.calls}
        return [b for b in self.D['state'][self.state()].get('buttons', []) if b in self.D['button'] and not hide.get(b)]
    def set_mood(self, mood):      # idle | starting | live | muted | failed
        if mood == self.mood: return
        was, self.mood, self.news = self.mood, mood, None
        if mood != 'idle': self.view.hush(); self.away = False; self.remove_treat(); self.stop_game(True)
        self.talking, self.mouth = False, 0
        self.stop_plan(8)
        if mood == 'idle': self.set_cloud(False)
        elif mood == 'failed': self.set_cloud(True, 12)
        elif mood == 'starting': self.set_cloud(True)
        else: self.set_cloud(self.does.openOnCall if was in ('idle', 'failed', 'starting') else self.open)
        self.show_cat()
    def set_voice(self, level):      # how loud the app is now -> his mouth. A short pause between words isn't the end of talking.
        now, on = self.clock(), self.mood in ('live', 'muted')
        self.mouth = int(on and level >= 0.02)
        if self.mouth: self.heard_at = now
        talking = on and now - self.heard_at < 0.9
        if talking != self.talking: self.talking = talking; self.view.cloud()

    # ---- plans. A plan is a list of steps: go (along his ledge), hop (to another), fall, pose (hold one), corner and play.
    def stop_plan(self, rest=4):
        self.plan.clear()
        if not self.test_busy(): self.act = self.turn_at = None
        self.corner = self.nap = False
        self.zoom_until = NEVER
        self.set_through(False)
        self.until = self.clock() + rest
    def set_plan(self, *steps): self.stop_plan(); self.plan.extend(steps)
    def start_meow(self):      # with his mouth open, when he sits or stands somewhere
        if self.mood != 'idle': return
        if self.calm or self.side or self.drag or self.test_busy(): self.sound('meow')
        else: self.set_plan(step('meow'))
    def meow_gap(self): return 60 * {'rarely': 20, 'some': 6}.get(self.does.meows, 1.5) * (0.5 + self.rnd.random())
    def set_lean(self, x, y): self.lx, self.ly = x, y
    def set_feet(self): self.x += self.lx; self.y += self.ly + self.mid; self.side = ''; self.set_lean(0, -self.mid)      # the same place, but as if he stood there
    def stand_on(self, perch):      # None = the floor
        self.side = ''; self.set_lean(0, -self.mid)
        area, w = self.area(), self.desk.top_of(perch.window) if perch else None
        if w: self.on, self.win, (self.from_, self.to), self.y = perch.window, w, self.ends(perch), w[1]
        else: self.on, self.win, (self.from_, self.to), self.y = 0, None, self.ground(area), area.bottom
        self.x = self.inside(self.x, 0.6); self.moved()
    def inside(self, x, by=1.0): return max(self.from_ + self.edge * by, min(self.to - self.edge * by, x))      # on his ledge
    def below(self):      # the first edge under his feet, or None for the floor
        all_ = [p for p in self.here() if p.top >= self.y - 4 and p.left + 20 < self.x < p.right - 20 and p.window != self.on]
        return min(all_, key=lambda p: p.top) if all_ else None
    def side_seen(self, win, x, wall, at): return all(self.desk.at(x + wall * 8, y) == win for y in at)
    def sides(self, p):      # the sides of a window he can climb: in sight, tall enough, and with room for him beside it
        w = self.desk.top_of(p.window)
        if not w: return []
        area, top, found = self.area(), w[1], []
        low = min(w[3], area.bottom) - self.reach
        if low - top < 2.4 * self.reach: return []
        for wall in (1, -1):
            x = w[0] if wall > 0 else w[2]
            seen = p.left <= w[0] + 2 if wall > 0 else p.right >= w[2] - 2
            if seen and area.left < x - wall * 1.6 * self.reach < area.right and self.side_seen(p.window, x, wall, (top + self.reach, (top + low) / 2, low - 4)):
                found.append(Bag(window=p.window, perch=p, x=x, wall=wall, top=top, low=low))
        return found
    def start_wall(self, asked=False):      # up a wall: the side of a window, or the side of the screen and sometimes on along the ceiling. False when there is none
        if self.calm or self.side: return False
        area, R = self.area(), self.reach
        walls, rest = self.walls(area), pose('cling', 1.6 + 2 * self.rnd.random())
        if self.win:      # he backs over the end of his window and down its side, then climbs up again or lets go
            here = next((p for p in self.perches() if p.window == self.on and p.left <= self.x <= p.right), None)
            all_ = self.sides(here) if here else []
            if not all_: return False
            w = self.rnd.choice(all_)
            down = w.top + R + self.dice(20, clamp(w.low - w.top - R, 21, 280))
            back = [step('climb', y=w.top + R), step('bend', pose='pull', x=w.x, y=w.top, wall=w.wall)] if self.luck(65) else [step('let')]
            self.set_plan(step('go', x=w.x + w.wall * R, free=True), step('bend', pose='pull', back=True, x=w.x, y=w.top, wall=w.wall), step('climb', y=down), rest, *back)
            return True
        all_ = [] if asked else [s for p in self.here() for s in self.sides(p)]
        if all_ and self.dice(2):      # a leap at the side of a window, then up and over its edge
            w = self.rnd.choice(all_)
            x = max(area.left + self.edge, min(area.right - self.edge, w.x - w.wall * (R + 40 * self.size)))
            grab = max(w.top + R + 10, min(w.low, area.bottom - 4 * R))
            self.set_plan(step('go', x=x, free=True, run=abs(x - self.x) > 420), step('hop', perch=w.perch, grab=w.wall, x1=w.x, y1=grab), rest,
                          step('climb', y=w.top + R), step('bend', pose='pull', x=w.x, y=w.top, wall=w.wall))
            return True
        if not walls:      # screens on both sides: only when you asked does he go all the way to the last one
            to = next((r for r in self.others() if self.walls(r)), None) if asked else None
            way = self.way(to) if to else []
            if not way: return False
            self.set_plan(*way, step('wall')); return True
        if len(walls) == 1: wall = walls[0]
        elif asked: wall = -1 if self.mouse[0] > (area.left + area.right) / 2 else 1
        elif self.dice(4): wall = 1 if self.x > (area.left + area.right) / 2 else -1
        else: wall = 1 - 2 * self.dice(2)
        x, top = area.right if wall > 0 else area.left, area.top + R
        steps = [step('go', x=x - wall * R, free=True, run=abs(x - self.x) > 420), step('bend', pose='mount', x=x, y=area.bottom, wall=wall, through=True)]
        if self.does.ceiling and -2 not in self.open_sides(area) and (asked or self.luck(60)):
            steps += [step('climb', y=top + 24 * self.size), rest, step('climb', y=top), step('bend', pose='over', x=x, y=area.top, wall=wall, through=True),
                      step('go', by=-wall * self.dice(200, clamp((area.right - area.left) * 0.6, 201, 760)), free=True), pose('hang', 2.5 + 2 * self.rnd.random()), step('let')]
        else:
            steps += [step('climb', y=area.bottom - R - self.dice(120, clamp((area.bottom - area.top) * 0.6, 121, 620))), rest]
            steps += [step('climb', y=area.bottom - R), step('bend', pose='mount', back=True, x=x, y=area.bottom, wall=wall, through=True)] if self.dice(2) else [step('let')]
        self.set_plan(*steps); return True
    def run_away(self):
        a, far = self.area(), 260 + self.dice(260)
        if self.x + far > a.right - self.edge or (self.x - far > a.left + self.edge and self.dice(2)): far = -far
        return step('go', by=far, run=True)
    def start_scare(self, gone):      # his window went away: jump out of his skin and run. It only moved: puff up and hang on.
        if gone or self.dice(3) == 0: self.sound('hiss')
        self.scared_at = self.clock()
        if gone: self.set_plan(*([pose('scare', 0.4), step('fall'), self.run_away(), pose('scare', 0.7)] if self.does.scare else [step('fall')]))
        elif self.corner and self.does.fall and self.luck(self.go.fallChance): self.start_slip()
        elif self.does.scare: self.set_plan(pose('scare', 0.8))
    def start_slip(self): self.set_plan(pose('scare', 0.25), step('fall', out=1 if self.x > (self.from_ + self.to) / 2 else -1), pose('sit', 1.2, shut=True))
    def start_zoomies(self, least=0):
        if self.calm or self.mood != 'idle': return
        self.follow = False; self.stop_game(); self.set_cloud(False); self.set_plan(pose('scare', 0.3))
        now = self.clock()
        self.zoom_until = now + max(least, self.go.zoomFor); self.until = self.zoom_until + 2; self.tired = True
        self.zoom_at = now + 60 * self.go.zoomEvery * (0.5 + self.rnd.random())

    # ---- from screen to screen
    def way(self, to, run=False):      # the steps from here to the floor of another screen, over the screens in between. Nothing when a film blocks the way.
        here, R, E = self.area(), self.reach, self.edge
        came, queue = {here.id: None}, [here]
        while queue and to.id not in came:
            r = queue.pop(0)
            for q in self.rooms:
                if not q.full and q.id not in came and self.touches(r, q): came[q.id] = r; queue.append(q)
        if to.id not in came:
            if to.full or any(r.full for r in self.rooms): return []
            came[to.id] = here
        path, r = [], to
        while r and r.id != here.id: path.insert(0, r); r = came[r.id]
        out, x, pace = [step('hop')] if self.win else [], self.x, 0 if run else 2.4 * self.go.walkSpeed
        for q in path:
            f, side = self.floor_of(here), self.touches(here, q)
            if q.left >= f[0] - 2 and q.right <= f[1] + 2 and abs(q.bottom - here.bottom) < 2: here = q; continue      # the same floor: just walk on
            if abs(side) == 1:      # a step up or down. He leaves the ground where he will be over the higher floor as he passes the edge
                up = math.sqrt(abs(here.bottom - q.bottom) + 34)
                k = max(0.5, (up - math.sqrt(34)) / (up + math.sqrt(34)))
                if q.bottom > here.bottom: k = 1 - k
                jump = 2.6 * R
                x = (here.right if side > 0 else here.left) - side * jump * k
                x1 = (q.left if side > 0 else q.right) + side * jump * (1 - k)
            else: x = x1 = max(max(here.left, q.left) + E, min(min(here.right, q.right) - E, x))      # one above the other: a drop, or a big leap
            out += [step('go', x=x, free=True, run=run, pace=pace), step('hop', to=q.id, x1=x1)]
            x, here = x1, q
        into = min(0.4 * (to.right - to.left), 200 + self.dice(500))
        return out + [step('go', x=to.right - into if x > (to.left + to.right) / 2 else to.left + into, free=True, run=run, pace=pace)]
    def look_round(self): l = bool(self.dice(2)); return [pose('sit', 1.1, left=l), pose('sit', 1.1, left=not l)]
    def start_tour(self):      # a new screen: in, a look round, to the far end, up the wall, onto a window, then zoomies. False when it is done.
        t = self.tour
        r = next((r for r in self.rooms if r.id == t.id and not r.full), None)
        while r and t.next:
            do = t.next[0]
            if do != 'zoom' and self.area().id != r.id:
                way = self.way(r, True)
                if not way: break
                if do == 'in': t.next.pop(0)
                self.set_plan(*way, *self.look_round()); return True
            t.next.pop(0)
            down = [step('hop')] if self.win else []
            if do == 'far':
                x = r.left + 2 * self.edge if self.x > (r.left + r.right) / 2 else r.right - 2 * self.edge
                self.set_plan(*down, step('go', x=x, free=True, pace=2.4 * self.go.walkSpeed), *self.look_round()); return True
            if do == 'wall' and self.does.walls and self.walls(r):
                if self.win: self.set_plan(step('hop'), step('wall')); return True
                if self.start_wall(True): return True
            if do == 'window' and self.does.climb and self.here(): self.set_plan(step('leap'), *self.look_round()); return True
            if do == 'zoom' and self.does.zoomies: self.start_zoomies(12); return True
        self.tour = None
        return False

    # ---- a costume. He runs to the nearest corner where the screens end, a cloud closes round him, and a film shows how he comes out of it. Whatever interrupts him, he ends up in it.
    def start_costume(self, id_):
        if self.mood != 'idle' or self.drag or (id_ != 'none' and id_ not in self.costumes): return
        self.stop_costume(); self.late = None; self.view.keep_costume(id_)
        if id_ == self.wear: return
        self.dressing = id_; self.view.load_wear(id_)      # it is read while he runs
        if self.calm or not self.visible(): self.stop_costume(); return
        self.stop_game(True); self.remove_treat(); self.set_cloud(False); self.sound('chirp'); self.wide_until = self.clock() + 1.4
        if self.test_busy(): self.plan[:] = [step('exit')]
        else: self.set_plan(step('let') if self.side else pose('sit', 0.45), step('exit'))
    def stop_costume(self):      # the end of the show, or the short way to it
        if not self.dressing: return
        id_, self.dressing = self.dressing, None
        self.view.end_film()
        if self.doing('dress'): self.act = None; self.until = self.clock() + 5; self.play_after = self.clock() + 3
        self.set_through(False)
        if id_ != self.wear: self.late = id_; self.step_late()
        if not (self.side or self.win or self.drag or self.test_busy()):
            r = self.area(); self.x = max(r.left + self.rim, min(r.right - self.rim, self.x)); self.up = False
        self.moved()
    def step_late(self):      # you stopped the show before the costume was read: he goes on, and wears it a moment later
        if self.late and self.view.wear_ready(): id_, self.late = self.late, None; self.view.put_on(id_); self.moved()
    def wears(self, id_, built):      # the view has the drawings ready
        self.wear, self.built, self.shown = id_, built or self.plain, None
        self.half = (48 if id_ == 'none' else 58) * self.size
        if self.pose: self.show_frame(self.pose, self.pose, 0)
    def way_out(self, s):      # down to the floor, to a screen that has an outer wall, and into its nearest corner
        r = self.area(); walls = self.walls(r)
        s.tries = (s.tries or 0) + 1
        if s.tries > 6: return []
        if self.win: return [step('hop'), s]
        if not walls:
            to = sorted((q for q in self.others() if self.walls(q)), key=lambda q: abs((q.left + q.right) / 2 - self.x))
            way = self.way(to[0], True) if to else []
            return way + [s] if way else []
        w = min(walls, key=lambda w: abs((r.right if w > 0 else r.left) - self.x)); x = r.right if w > 0 else r.left
        return [step('go', x=x - w * 44 * self.size, free=True, run=True), step('dress', w=w, x=x, room=r)]
    def start_film(self, s):      # a cloud closes round him. In it he changes, and the film goes on with how he comes back
        s.clip = self.view.open_wear(self.dressing)
        if not s.clip: self.dressing = self.wear; self.stop_costume(); return      # it can't be read: he stays as he is
        self.set_through(True); self.view.start_film(s); s.at = self.last = self.clock()
    def switch_wear(self, s):      # nobody sees him now
        s.worn = True; self.view.hide_drawing(); self.view.put_on(self.dressing)
        self.x = s.x - s.w * s.clip['end'] * self.size
        self.stand_on(None); self.flip, self.up, self.turn_at, self.rise_at = s.w > 0, False, None, None
        self.picture('sit', part=0)

    def move_to(self, r):      # straight onto another screen, just inside its edge: his own is gone, or a film started there
        self.plan.clear(); self.act = self.turn_at = None; self.stop_plan(3); self.on, self.win, self.up, self.side = 0, None, True, ''
        self.set_lean(0, -self.mid)
        self.x, self.y = max(r.left + self.rim, min(r.right - self.rim, self.x)), r.bottom
        self.stand_on(None)
    def update_rooms(self):      # looks now and then: a screen was plugged in or taken away, moved, or filled by a film
        if self.drag: return
        was, now = self.rooms, self.read_rooms()
        if not now: return
        self.rooms = now
        def same(rooms): return [(r.id, r.full, tuple(r.all), r.left, r.top, r.right, r.bottom) for r in rooms]
        if same(was) == same(now): return
        new = [r for r in now if not any(q.id == r.id or tuple(q.all) == tuple(r.all) for q in was)]
        if len(now) > len(was) and new and self.on_if('explore'):
            self.tour = Bag(id=new[0].id, next=['in', 'far', 'wall', 'window', 'zoom']); self.until = min(self.until, self.clock() + 2)
        if self.tour and not any(r.id == self.tour.id for r in now): self.tour = None
        mx, my = self.x + self.lx, self.y + self.ly
        r = self.room_at(mx, my); q = r.all
        w = self.desk.top_of(self.on) if self.win else None
        if not w and not (q[0] - 2 <= mx <= q[2] + 2 and q[1] - 2 <= my <= q[3] + 2):      # his screen is gone: he drops in at the top of the nearest one
            self.move_to(r); self.y = r.top + self.tall; self.moved()
            self.set_plan(step('fall'), *([pose('scare', 0.8)] if self.does.scare else []))
        elif self.side and not self.win:
            if not self.test_busy(): self.stop_plan(2)      # the wall or ceiling he is on may have moved: down first
        elif not self.win:
            self.from_, self.to = self.ground(r)
            if not self.test_busy() and self.mood == 'idle': self.stop_plan(2)

    def choose_next(self):
        now, go, does = self.clock(), self.go, self.does
        if not self.calm and not self.nap and self.view.volume > 0 and now >= self.meow_at: self.meow_at = now + self.meow_gap(); self.start_meow(); return
        rest = go.restMin + (go.restMax - go.restMin) * self.rnd.random()
        self.until = now + rest
        if self.calm: return
        if self.nap: self.nap = False; self.set_plan(self.stretch()); self.until = now + rest; return
        if self.tour and not self.still and self.start_tour(): return
        if self.tired:      # after zoomies he drops
            self.tired = False
            if does.nap: self.nap = True; self.until = now + go.napMin; return
        if does.zoomies and not self.still and now >= self.zoom_at: self.start_zoomies(); return
        can = ['nap'] * bool(does.nap) + ['wash'] * 2 * bool(does.wash)
        if not self.still:
            if does.walk: can += ['walk'] * 3 + ['roam'] * 3 * bool(self.others())
            if does.climb: can += ['climb'] * 2
            if does.walls: can += ['wall'] * 3
            if self.win:
                if does.lick and self.to >= self.win[2] - 1: can += ['lick'] * 2
                if does.corner: can += ['corner'] * 2
        if not can: return
        do = self.rnd.choice(can)
        if do == 'nap': self.nap = True; self.until = now + go.napMin + (go.napMax - go.napMin) * self.rnd.random()
        elif do == 'wash': self.set_plan(pose('wash', 4 * self.cycle['wash'] / 1000)); self.until = now + rest + 4
        elif do == 'walk': self.set_plan(step('go', by=self.dice(120, 520) * (1 - 2 * self.dice(2)))); self.until = now + rest
        elif do == 'climb':
            all_, to = [p for p in self.here() if p.window != self.on], None
            if all_ and (not self.on or self.dice(2)): to = self.rnd.choice(all_)
            elif not self.on: return
            self.set_plan(step('hop', perch=to)); self.until = now + min(rest, 8)
        elif do == 'roam':      # over to another screen
            way = self.way(self.rnd.choice(self.others()))
            if way:
                if does.climb and self.dice(2): way.append(step('leap'))
                self.set_plan(*way); self.until = now + rest
        elif do == 'wall': self.start_wall()
        elif do == 'lick':      # the buttons at the end of a title bar: close is the last, minimise the third from the end
            button = 18 if self.dice(2) else 78
            self.set_plan(step('go', x=self.win[2] - button - self.plain.get('tongue', 9) * self.size, free=True), pose('lick', 5, through=True), step('go', by=-90))
        elif do == 'corner':
            right = bool(self.dice(2))
            self.set_plan(step('go', x=self.to - self.edge * 0.6 if right else self.from_ + self.edge * 0.6, free=True), step('corner', right=right, s=6))
    def stretch(self): return pose('stretch', self.cycle['stretch'] / 1000, once=True)

    # ---- one moment of the step he is on. True while there is one.
    def begin(self, now):      # takes the next step from the plan. False: there is none. None: there is, but not to act on yet
        if not self.plan and now < self.zoom_until: self.plan_dash()
        if not self.plan: return False
        s = self.act = self.plan.pop(0)
        s.at, s.v, self.busy, self.corner = now, float(s.v or 0), True, s.do == 'corner'
        self.set_through(s.do != 'let' and (s.through or (self.side and not self.win)))      # on the screen's own edges he is never in the way of a click
        if s.do == 'go':
            if s.by is not None:
                s.x = self.x + s.by
                if s.x > self.to - self.edge or s.x < self.from_ + self.edge: s.x = self.x - s.by
            if not s.free: s.x = self.inside(s.x)
        elif s.do == 'wall': self.act = None; self.start_wall(True); return None
        elif s.do == 'exit': self.act = None; self.plan[:0] = self.way_out(s); return None
        elif s.do == 'leap':
            self.act = None
            all_ = [p for p in self.here() if p.window != self.on]
            if all_: self.plan.insert(0, step('hop', perch=self.rnd.choice(all_)))
            return None
        elif s.do in AIR: self.take_off(s, now)
        return True
    def plan_dash(self):      # zoomies: another dash or another leap
        all_, area, to = [p for p in self.here() if p.window != self.on], self.area(), self.others()
        w = 1 if self.x > (area.left + area.right) / 2 else -1
        if to and self.dice(3) == 0: self.plan += self.way(self.rnd.choice(to), True)
        elif self.does.walls and not self.win and self.dice(6) == 0 and w in self.walls(area):
            x = area.right if w > 0 else area.left
            self.plan += [step('go', x=x - w * self.reach, free=True, run=True), step('bend', pose='mount', x=x, y=area.bottom, wall=w, through=True),
                          step('climb', y=area.bottom - self.reach - self.dice(120, 380)), step('let')]
        elif self.does.climb and self.dice(5) < 2 and (all_ or self.on): self.plan.append(step('hop', perch=self.rnd.choice(all_) if all_ and self.dice(3) else None))
        else:
            far = 260 + self.dice(380)
            self.plan.append(step('go', by=-far if self.x > (self.from_ + self.to) / 2 else far, run=True, dash=True))
    def drop_kind(self):      # with an engine he comes down slowly and brakes. In a space suit he floats
        c = (self.D.get('costume') or {}).get(self.wear) if self.wear != 'none' and not self.calm else None
        if not c: return ''
        return 'hover' if c.get('ride') == 'ship' or c.get('back') == 'tanks' else 'float' if c.get('head') == 'space' or c.get('body') == 'suit' else ''
    def take_off(self, s, now):      # through the air: a crouch, real gravity, a soft landing
        E = self.edge
        if s.do == 'let':      # off a wall or the ceiling. From here on his place is where his feet will be.
            s.was, s.wall, s.edge, self.turn_at = self.side, self.wall, self.x, None
            if s.was == 'top': self.y += self.turn
            else: self.x -= self.wall * self.reach; self.y += self.reach
            self.side, self.up = '', True
        s.x0, s.y0 = self.x, self.y
        to = next((r for r in self.rooms if r.id == s.to), None) if s.to is not None else None
        area = self.area(); f = self.ground(area)
        if s.leap: s.x1, s.y1 = self.inside(s.m[0] - s.w * 27 * self.size, 0.6), self.y
        elif s.grab: s.edge = s.x1; s.x1 -= s.grab * self.reach; s.y1 += self.reach
        elif to: s.y1 = to.bottom
        else:
            s.x1 = max(f[0] + E * 0.6, min(f[1] - E * 0.6, self.x))
            if s.out:
                s.x1 = max(f[0] + E, min(f[1] - E, self.x + s.out * self.body * 1.1))
                self.x = s.x1; s.perch = self.below(); self.x = s.x0
            elif s.do != 'hop': s.perch = self.below()
            if s.perch: l, t = self.ends(s.perch); s.x1, s.y1 = max(l + E * 0.6, min(t - E * 0.6, s.x1)), s.perch.top
            else: s.y1 = area.bottom
        if s.leap: over = clamp(self.y - s.m[1] - self.mid, 26.0, 150.0)
        elif s.do != 'hop': over = 14 if s.out else 0
        else: over = 26 if s.y1 >= s.y0 else 34
        s.high = min(s.y0, s.y1) - over
        s.v0 = -math.sqrt(2 * PULL * (s.y0 - s.high))
        s.air = max(0.05, -s.v0 / PULL + math.sqrt(2 * max(0.0, s.y1 - s.high) / PULL))
        s.soft = self.drop_kind() if s.do == 'fall' else ''
        if s.soft: s.air = clamp(0.25 + (s.y1 - s.y0) / (260 if s.soft == 'float' else 420), 0.3, 2.6 if s.soft == 'float' else 1.9)
        s.pre, s.land = 0.24 if s.do == 'hop' else 0, 0.3 if s.grab else 0.28
        if now < self.zoom_until: s.pre *= 0.55; s.land *= 0.6
        if self.calm: s.pre = s.land = 0; s.air = 0.001

    def step_act(self, now, dt):
        if not self.act:
            began = self.begin(now)
            if not began: return began is None
        s = self.act
        if s: getattr(self, 'do_' + ('air' if s.do in AIR else s.do))(s, now, dt, now - s.at)
        return True

    def do_go(self, s, now, dt, since):
        if not (s.run or self.side or self.treat) and self.touch():      # you are reaching for him: he waits. Not with a treat: your hand is on him because you gave it to him
            self.set_beat(60); self.picture('sit'); s.at, s.v = now, 0.0; return
        self.set_beat(16)
        left = s.x - self.x
        if not self.side and not self.get_up(): s.at = now; return
        if abs(left) > 1 and not self.side and not self.face(left < 0): s.at, s.v = now, 0.0; return
        far = abs(left)
        by = dt * self.speed(s, self.go.runSpeed if s.run else s.pace or self.go.walkSpeed, far, dt)
        if far <= max(by, 1) or since > (90 if s.pace else 30) or (s.dash and now > self.zoom_until):
            if far <= by + 1: self.x = s.x
            self.act = None
        else: self.x += sign(left) * by; self.step_paces('ceil' if self.side else 'run' if s.run else 'walk', by)
        self.moved()
    def do_climb(self, s, now, dt, since):      # up a wall, or backing down it. On a window he waits when you reach for him.
        self.set_beat(16)
        if self.side != 'wall': self.act = None; return
        if self.win and not s.fast and not self.treat and self.touch(): self.picture('cling'); s.at, s.v = now, 0.0; return
        left = s.y - self.y; far = abs(left)
        by = dt * self.speed(s, self.go.climbSpeed * (3.5 if now < self.zoom_until else 3 if s.fast else 1), far, dt)
        if far <= max(by, 1) or since > 40: self.y = s.y; self.act = None
        else: self.y += sign(left) * by; self.step_paces('climb', -sign(left) * by)
        self.moved()
    def do_bend(self, s, now, dt, since):      # round a corner: floor to wall (mount), wall to ceiling (over), a window's side to its top (pull). Backwards for the way down.
        self.set_beat(16)
        w, M, R = s.wall, self.mid, self.reach
        if not s.on:
            if not self.side and not (self.get_up() and self.face(w < 0)): s.at = now; return
            s.on, s.at, since, self.wall, self.x, self.y = True, now, 0, w, s.x, s.y
            self.side = self.side or 'wall'
            s.a, s.b = {'mount': ((-w * R, -M), (-w * M, -R)), 'over': ((-w * M, R), (-w * R, M))}.get(s.pose, ((-w * M, R), (w * R, -M)))
            if s.back: s.a, s.b = s.b, s.a
        p = min(1.0, since * 1000 / (self.cycle[s.pose] * (0.6 if now < self.zoom_until else 1)))
        e = p * p * (3 - 2 * p)
        self.set_lean(s.a[0] + (s.b[0] - s.a[0]) * e, s.a[1] + (s.b[1] - s.a[1]) * e)
        self.picture(s.pose, part=1 - p if s.back else p)
        if p >= 1:      # his middle is where it should be: now say what he is on
            mx, my = self.x + self.lx, self.y + self.ly
            self.act, self.up = None, True
            if s.pose == 'over': self.side = 'top'; self.flip = not self.flip; self.set_lean(0, M); then = 'hang'
            elif (s.pose == 'mount') == bool(s.back): self.side = ''; self.set_lean(0, -M); then = 'walk'; s.through and self.plan.insert(0, step('go', x=s.x - w * self.rim, free=True))
            else: self.side = 'wall'; self.set_lean(-w * M, 0); self.paces = 0; then = 'climb'
            self.x, self.y = mx - self.lx, my - self.ly
            self.picture(then, part=0)
        self.moved()
    def do_air(self, s, now, dt, since):
        self.set_beat(16)
        M, R = self.mid, self.reach
        if s.do == 'hop' and not s.go:
            if not self.get_up() or (abs(s.x1 - s.x0) > 4 and not self.face(s.x1 < s.x0)): s.at = now; return
            s.go, s.at, since = True, now, 0
        a = since - s.pre
        if a < 0: self.picture('jump', part=0.3 * since / s.pre); return
        if a < s.air:
            self.x, self.y = s.x0 + (s.x1 - s.x0) * a / s.air, s.y0 + s.v0 * a + PULL / 2 * a * a
            if s.soft:
                p = a / s.air; self.y = s.y0 + (s.y1 - s.y0) * (1.35 * p - 0.35 * p * p if s.soft == 'float' else p * p * (3 - 2 * p))
                if s.soft == 'float': self.x += math.sin(a * 3.2) * 20 * self.size * p * (1 - p)
            q = a * 1000 / self.cycle['drop']; self.set_lean(0, -M)
            if s.do == 'fall': self.picture('fall')
            elif s.was == 'top' and q < 1: self.set_lean(0, (M - self.turn) * (1 - q) - M * q); self.picture('drop', part=q)      # he turns over
            elif s.was == 'wall' and q < 0.6:      # he pushes off
                q /= 0.6; self.x = s.edge
                self.set_lean(-s.wall * (M + (R - M) * q), -R + (R - M) * q); self.picture('mount', part=1 - q)
            else: self.picture('jump', part=0.5 + 0.199 * clamp((s.v0 + PULL * a) / 800, -1.0, 1.0))
            self.moved(); return
        if not s.down:      # there. Unless the window has gone from under him.
            s.down, self.up, self.x, self.y = True, True, s.x1, s.y1
            w = self.desk.top_of(s.perch.window) if s.perch else None
            if s.perch and (not w or abs(w[1] - s.perch.top) > 40):
                self.on, self.win, self.act = 0, None, None; self.set_lean(0, -M); self.plan[:] = [step('fall')]; return
            if not s.soft and s.y1 - min(s.y0, s.high) > 220: self.sound('thud')
            if s.grab: self.on, self.win, self.from_, self.to, self.side, self.wall, self.x = s.perch.window, w, s.perch.left, s.perch.right, 'wall', s.grab, s.edge
            elif not s.leap: self.stand_on(s.perch)
        l = min(1.0, (a - s.air) / max(0.001, s.land))
        if s.grab: self.set_lean(-s.grab * (R + (M - R) * l), -M + (M - R) * l); self.picture('mount', part=0.4 + 0.6 * l)
        else: self.picture('jump', part=0.7 + 0.3 * l)
        if l >= 1:
            self.act = None
            if s.grab: self.y -= R; self.set_lean(-s.grab * M, 0); self.paces = 0; self.picture('climb', part=0)
        self.moved()
    def do_pose(self, s, now, dt, since):
        self.set_beat(self.pace(s.pose))
        if s.pose == 'lick' and not (self.get_up() and self.face(False)): s.at = now; return
        if s.left is not None and not self.face(s.left): s.at = now; return
        self.picture(s.pose, shut=bool(s.shut), part=since / s.s if s.once else -1)
        if s.pose == 'lick' and self.touch(): self.stop_plan(3); self.picture('sit'); return
        if since >= s.s: self.act = None; self.set_through(False)
    def do_meow(self, s, now, dt, since):
        if not s.on:
            if self.up: self.picture('sit'); s.at = now; return
            s.on, s.at, since, s.s = True, now, 0, max(0.5, self.sound('meow'))
        self.set_beat(60); self.picture('sit', mouth=since < s.s * 0.85)
        if since >= s.s + 0.2: self.act = None
    def do_stalk(self, s, now, dt, since):      # low on his front paws, his back end wiggling. Move the cursor away and he lets it be.
        if not (self.get_up() and self.face(s.left)): s.at = now; return
        if not s.on: s.on = True; self.sound('chirp')
        if abs(self.mouse[0] - s.m[0]) + abs(self.mouse[1] - s.m[1]) > 50: self.stop_plan(2); return
        self.set_beat(33); self.picture('stalk', part=min(0.999, since * 1000 / self.cycle['stalk']))
        if since * 1000 >= self.cycle['stalk']: self.act = None
    def do_eat(self, s, now, dt, since):      # bite by bite, from the side he stands on
        if not (self.get_up() and self.face(s.left)): s.at = now; return
        if not self.treat: self.act = None; return
        if not s.on: s.on, self.treat.is_, s.next = True, 'eaten', 0.0
        if since >= s.next: s.next += 1.3; self.sound('crunch')
        self.view.bite(min(1.0, since / s.s), bool(s.left))
        self.set_beat(33); self.picture('eat')
        if since >= s.s: self.remove_treat(); self.act = None
    def do_purr(self, s, now, dt, since):
        if self.up: self.picture('sit'); s.at = now; return
        if s.pet and now - self.pet_at < 1.4: s.s = since + 0.8
        if since >= (s.next or 0): s.next = since + max(1.0, self.sound('purr') - 0.4)
        self.set_beat(self.pace('purr')); self.picture('purr')
        if since >= s.s: self.act = None; self.until = now + 6
    def do_dress(self, s, now, dt, since):
        self.set_beat(16)
        if not s.clip:
            self.picture('sit')
            if not self.up and self.view.wear_ready(): self.start_film(s)
            return
        f = int(since * s.clip['fps'])
        if not s.worn and f >= s.clip.get('cover', 0): self.switch_wear(s)
        if f < s.clip['frames']: self.view.film(f)
        else: self.stop_costume(); self.sound('meow')
    def do_stay(self, s, now, dt, since):      # beside your cursor. He looks at it, bats when it moves close by, and curls up when it rests for long.
        quiet, off = now - self.mouse_at, self.mouse[0] - self.x
        if self.side: name = 'cling' if self.side == 'wall' else 'hang'; self.set_beat(self.pace(name)); self.picture(name)
        elif quiet > 25 and self.does.nap: self.set_beat(self.pace('nap')); self.picture('nap')
        elif not self.touch() and abs(off) > 12 and not self.face(off < 0): pass
        elif quiet < 0.7 and self.does.play and not self.touch() and self.near(0.7): self.set_beat(33); self.picture('play')
        else: self.set_beat(min(100, self.pace('sit'))); self.picture('sit', shut=self.blink())
    def do_corner(self, s, now, dt, since):      # batting at the corner. Brush past him fast, or knock the window, and he may slip.
        self.set_beat(33)
        if self.flip == bool(s.right) and not self.face(not s.right): return
        self.picture('play' if since % 3 < 2.2 else 'sit')
        if not s.poked and self.mouse_speed > 1100 and self.touch():
            s.poked = True
            if self.does.fall and self.luck(self.go.fallChance): self.start_slip(); return
        if since >= s.s: self.act = None; self.corner = False
    def do_play(self, s, now, dt, since):      # after the cursor, along his own ledge, until his paw reaches it. Under the cursor he holds still, so a tap always lands.
        self.set_beat(16)
        off, paw = self.mouse[0] - self.x, 27 * self.size
        if self.touch(): s.v = 0.0; self.picture('sit')
        elif (off < 0) != self.flip and not self.face(off < 0): s.v = 0.0
        elif abs(off) > paw + 8:
            to = self.inside(self.x + sign(off) * min(dt * self.speed(s, self.go.runSpeed * 0.5, abs(off) - paw, dt), abs(off) - paw))
            if abs(to - self.x) > 0.2:
                if self.get_up(): by = abs(to - self.x); self.x = to; self.step_paces('run', by); self.moved()
            else: s.v = 0.0; self.picture('play')
        else: s.v = 0.0; self.picture('play')
        if since >= self.go.playFor or now - self.mouse_at > 2 or not self.watch: self.act = None; self.play_after = now + (0.3 if self.game else self.go.playPause)

    # ---- your cursor
    def touch(self):
        return abs(self.mouse[0] - self.x - self.lx) < self.body * (0.5 if self.side else 0.42) and abs(self.mouse[1] - self.y - self.ly) < self.tall / 2 + 8
    def near(self, by=1): return math.hypot(self.mouse[0] - self.x - self.lx, self.mouse[1] - self.y - self.ly) < self.go.playReach * by
    def blink(self): return bool(self.does.blink) and not self.calm and self.clock() % self.go.blinkEvery < 0.2
    def step_watch(self, now):      # your cursor comes close and he sees it: his eyes follow it. Too far away for too long and he lets it go.
        if self.near(): self.watch, self.far_at = True, None
        elif self.watch:
            if self.near(1.6): self.far_at = None
            elif self.far_at is None: self.far_at = now
            elif now - self.far_at >= (self.go.loseAfter or 3): self.watch, self.far_at = False, None
        b = self.game.ball if self.game and self.game.ball.is_ not in ('lies', 'in') else None
        self.look = (0, 0)
        if self.calm or self.mood != 'idle' or not self.on_if('gaze') or not (b or self.watch): return
        dx, dy = (b.x if b else self.mouse[0]) - self.x - self.lx, (b.y if b else self.mouse[1]) - (self.y - 34 * self.size)
        far = math.hypot(dx, dy)
        if far >= 9 * self.size: self.look = tuple(sign(d) if abs(d) > 0.38 * far else 0 for d in (dx, dy))
    def step_away(self, now):      # you left: he sleeps until you are really back. A key press, or a mouse that keeps moving; one short nudge doesn't wake him.
        idle = self.desk.idle()
        if idle is None: self.away = False; return      # this desktop doesn't say
        if idle < 0.6 and self.mouse == self.was_mouse: self.key_at = now; self.typed += 1      # input, and the mouse is where it was: a key
        else: self.typed = 0
        self.was_mouse = self.mouse
        after = self.go.awayAfter or 0
        if not self.away:
            if not self.on_if('napAway') or not self.does.nap or self.calm or after <= 0 or idle < after or self.open or self.treat or self.test_busy(): return
            self.stop_game(); self.away, self.awake = True, 0; self.stop_plan(1); self.nap = True; return
        if idle < 0.7: self.awake += 0.6
        elif idle > 6: self.awake = 0
        if self.awake < 4 and self.typed < 2:
            if not self.nap and not self.act and not self.plan: self.nap = True
            return
        self.away = False; self.set_plan(self.stretch(), step('meow'))
    def step_pet(self, now):      # you stroke him: the cursor goes back and forth over him, no button pressed. He shuts his eyes and purrs for as long as you go on.
        x = self.mouse[0]
        if not self.touch() or self.desk.pressed():
            if now - self.pet_at > 0.8: self.strokes, self.stroke_x, self.stroke_w = 0, x, 0
            return
        by = x - self.stroke_x
        if by * self.stroke_w > 0: self.stroke_x = x
        elif abs(by) > 12: self.strokes += 1; self.stroke_w, self.stroke_x, self.pet_at = sign(by), x, now
        if now - self.pet_at > 1.2: self.strokes = 0; return
        if self.strokes >= 3:
            self.play_after = self.pounce_at = now + (1.5 if self.game else 8)
            if not self.doing('purr') and 'purr' in self.plain['at'] and not self.side and not self.treat and not self.test_busy(): self.set_plan(step('purr', s=0.6, pet=True))
    def may_pounce(self, now):      # your cursor lies still near him, on his level or a little over it, and you are not typing
        if not self.on_if('pounce') or self.desk.blind or self.calm or self.still or self.nap or self.side or now < self.pounce_at or now - self.key_at < 12: return False
        dx, up = abs(self.mouse[0] - self.x), self.y - self.mouse[1]
        return (2.5 < now - self.mouse_at < 25 and self.body < dx < self.go.playReach * 1.6 and -4 < up < 190
                and self.from_ + self.edge < self.mouse[0] < self.to - self.edge)
    def start_pounce(self):
        m = self.mouse
        self.pounce_at = self.clock() + self.go.pounceEvery * (0.6 + 0.8 * self.rnd.random())
        w = 1 if m[0] > self.x else -1
        first = [step('go', x=m[0] - w * 150, free=True, pace=1.6 * self.go.walkSpeed)] if abs(m[0] - self.x) > 170 else []
        self.set_plan(*first, step('stalk', m=m, left=w < 0), step('hop', leap=True, m=m, w=w), pose('play', 1.6))

    # ---- the treat: a fish you drag to him. Let go of it anywhere and he comes and gets it.
    def move_fish(self, x, y):      # y: its underside
        r, f = self.room_at(x, y), self.treat; w, h = self.view.fish_box()
        f.x, f.y = max(r.left + w / 2, min(r.right - w / 2, x)), max(r.top + h, min(r.bottom, y)); self.view.place_fish(f.x, f.y)
    def new_treat(self):
        if not self.has_treat or self.mood != 'idle' or self.treat or not self.visible(): return
        self.away = self.follow = False; self.stop_game()
        x = self.x + self.lx; r = self.room_at(x, self.y + self.ly); far = self.body / 2 + 55
        w = -1 if x + far + 55 > r.right else 1
        self.treat = Bag(is_='new', at=self.clock(), ask=NEVER, v=0.0, tries=0)
        if not self.test_busy(): self.stop_plan(60)
        self.view.show_fish(True); self.view.bite(0, False); self.move_fish(x + w * far, self.y + self.ly - 20); self.set_cloud(True)
    def remove_treat(self):
        if self.treat: self.treat = None; self.view.show_fish(False)
    def take_fish(self):
        f = self.treat
        if f and f.is_ != 'eaten':
            f.is_, f.at, f.v = 'held', self.clock(), 0.0; self.set_cloud(False)
            if not self.test_busy(): self.stop_plan(4)
    def drop_fish(self):
        f = self.treat
        if f and f.is_ == 'held': f.is_, f.v, f.at = 'falls', 0.0, self.clock()
    def ledge(self, x, y):      # what lies under this place: a window's top edge, or the floor
        r = self.room_at(x, y)
        all_ = [p for p in self.perches() if y - 6 <= p.top < r.bottom - 30 and p.left + 4 < x < p.right - 4]
        p = min(all_, key=lambda p: p.top) if all_ else None
        return Bag(perch=p, room=r, y=p.top if p else r.bottom)
    def route_to(self, p, room, x, y):      # the way to something that lies there: on the window p, or on the floor of that screen
        l, t = (p.left, p.right) if p else (room.left, room.right)
        self.set_route(Bag(kind='top' if p else 'floor', key=('top', p.window, int(p.left / 40)) if p else ('floor', room.id), x=max(l + self.edge, min(t - self.edge, x)), y=y, perch=p, room=room, far=0))
        if self.plan: self.plan.pop()      # without the waiting at the end
    def on_same(self, p): return self.on == (p.window if p else 0)
    def step_treat(self, now, dt):      # True while he sits and looks at it. Otherwise he is on his way, or eating.
        f, E = self.treat, self.edge
        since = now - f.at
        if f.is_ == 'new':
            if since > 8: f.is_, f.v, f.at = 'falls', 0.0, now      # you didn't take it: he gets it himself
        elif f.is_ == 'falls':
            l = self.ledge(f.x, f.y)
            if abs(f.x - self.x) < self.body * 0.8 and self.y - self.tall * 1.2 < f.y <= self.y + 24 and not self.side:      # on him: it lands at his feet
                l = Bag(perch=Perch(window=self.on, left=self.from_, right=self.to, top=self.y) if self.win else None, room=self.area(), y=self.y)
            f.v += PULL * dt; y = f.y + f.v * dt
            if y >= l.y or self.calm:
                f.is_, f.at, f.ledge, f.tries = 'lies', now, l, 0; self.move_fish(f.x, l.y)
                if self.open: self.set_cloud(False)
                if not self.test_busy(): self.stop_plan(60)
            else: self.move_fish(f.x, y)
            self.set_beat(16)
        elif f.is_ == 'lies':
            p = f.ledge.perch
            if p:      # its window moved or closed?
                w = self.desk.top_of(p.window)
                if not w or abs(w[1] - p.top) > 2 or not w[0] <= f.x <= w[2]:
                    f.is_, f.at, f.v = 'falls', now, 0.0
                    if not self.test_busy(): self.stop_plan(60)
                    return False
            if since > 45: self.remove_treat(); self.stop_plan(4); self.start_meow(); return False      # he can't get there
            if self.act or self.plan: return False
            if not self.side and abs(self.y - f.y) < 3 and self.on_same(p):      # he walks up until it lies under his mouth, then eats
                w, bite = -1 if self.x > f.x else 1, self.plain.get('bite', 16) * self.size
                x = f.x - w * bite
                if not self.from_ + E * 0.6 <= x <= self.to - E * 0.6: w = -w; x = self.inside(f.x - w * bite, 0.6)
                self.set_plan(step('go', x=x, free=True, run=abs(x - self.x) > 240, pace=2 * self.go.walkSpeed), step('eat', left=w < 0, s=2.6), step('purr', s=5)); return False
            f.tries += 1
            if f.tries > 6: f.at = now - 60; return False
            self.route_to(p, f.ledge.room, f.x, f.y); return False
        elif f.is_ != 'held':      # eaten
            if not self.doing('eat'): self.remove_treat()
            return False
        if f.is_ == 'lies' or self.act or self.plan: return False
        if self.side: self.plan.append(step('let')); return False
        if f.is_ != 'falls': self.set_beat(33)
        off = f.x - self.x
        if abs(off) > 14 and not self.face(off < 0): return True
        self.picture('sit', mouth=f.is_ == 'held' and since % 2.4 < 0.4)
        if f.is_ == 'held' and now >= f.ask: f.ask = now + 4; self.sound('meow')      # he asks for it
        return True

    # ---- play mode: a slingshot comes up from the bottom of the screen, with a ball. Shot: he races after it and leaps. Only dropped: he stalks it.
    def move_ball(self, x, y): b = self.game.ball; b.x, b.y = x, y; self.view.place_ball(x, y, 90 * round(b.turn / 90) % 360)
    def set_band(self, x, y): self.view.band(round(x), round(y))      # the rubber band, from both arms to here: x to the right of the slingshot, y over the floor, both in his own pixels
    def start_game(self):
        if not self.has_game or self.mood != 'idle' or not self.visible(): return
        if self.game:
            if not self.game.over: return
            self.stop_game(True)
        r = self.area()
        if r.full: return
        self.remove_treat(); self.away = self.follow = self.still = False; self.tour = None
        if not self.test_busy(): self.stop_plan(4)
        x, now, side = self.x + self.lx, self.clock(), 67 * self.size
        w = -1 if x > (r.left + r.right) / 2 else 1
        # ball.is_: in (not out yet), held, loaded (on the slingshot), flies, lies. on: what it rolls on. hits: how often he has tapped it; at 4 he has had enough until you touch it again
        self.game = Bag(x=max(r.left + side, min(r.right - side, x + w * 125 * self.size)), floor=r.bottom, room=r.id, rise=0.0, over=False, fast=True, touched=now, shot_at=now - 9, toss=w,
                        knocked=False, v=0.0, leap_at=now, route=False, tries=0, perches=[], perch_at=now,
                        ball=Bag(is_='in', x=0.0, y=0.0, vx=0.0, vy=0.0, shot=False, hits=99, turn=0.0))
        self.view.show_sling(True); self.view.place_sling(self.game.x, self.game.floor, 48); self.set_band(0, 37)
        self.play_after = now; self.set_cloud(True); self.close_at = now + 5
    def stop_game(self, at_once=False):      # the ball goes and the slingshot sinks back. At once: a call, a film, or he is hidden.
        g = self.game
        if not g: return
        self.view.show_ball(False)
        if at_once: self.view.show_sling(False); self.game = None
        elif not g.over: g.over, g.ball.is_ = True, 'in'; self.set_band(0, 37)
        if self.open: self.view.cloud()
    def grab_ball(self):
        g = self.game
        if not g or g.over: return
        b = g.ball; b.is_, b.on, b.vx, b.vy, b.shot = 'held', None, 0.0, 0.0, False
        g.touched, g.bat, g.route = self.clock(), None, False
        if self.open: self.set_cloud(False)
    def drag_ball(self, x, y):      # in your hand. Near the slingshot it snaps into the band, and from there you pull. Far beyond the band it comes out again.
        g = self.game
        if not g or g.ball.is_ not in ('held', 'loaded'): return
        b, dx, dy, now = g.ball, x - g.x, y - (g.floor - self.pouch), self.clock()
        far, g.touched = math.hypot(dx, dy), now
        if b.is_ == 'held' and far < 18 * self.size: b.is_ = 'loaded'
        elif b.is_ == 'loaded' and far > 2.4 * self.pull_max: b.is_, g.shot_at, b.vx, b.vy = 'held', now, 0.0, 0.0
        r = self.room_at(x, y)
        if b.is_ == 'loaded':
            k = min(1.0, self.pull_max / max(1.0, far))
            x, y = g.x + dx * k, min(g.floor - self.ball_r, g.floor - self.pouch + dy * k)
            self.set_band((x - g.x) / self.size, (g.floor - y) / self.size)
        else: self.set_band(0, 37)
        self.move_ball(max(r.left + self.ball_r, min(r.right - self.ball_r, x)), max(r.top + self.ball_r, min(r.bottom - self.ball_r, y)))
    def drop_ball(self):      # you let go. Pulled back: it flies the other way. Not pulled, or not on the slingshot at all: it just falls.
        g = self.game
        if not g or g.ball.is_ not in ('held', 'loaded'): return
        b, now = g.ball, self.clock()
        dx, dy = g.x - b.x, g.floor - self.pouch - b.y
        b.shot = b.is_ == 'loaded' and math.hypot(dx, dy) > 10 * self.size
        b.is_, b.on, b.hits, b.landed, b.vx, b.vy = 'flies', None, 0, False, 0.0, 0.0
        g.touched, g.v, g.tries, g.route, g.fast = now, 0.0, 0, False, True
        if b.shot: k = 1900 / self.pull_max; b.vx, b.vy, g.shot_at, g.from_ = dx * k, dy * k, now, (dx / self.size, dy / self.size)
    def step_toys(self, now, dt, slow):      # the slingshot and the ball by themselves: rising, flying, bouncing, rolling
        g = self.game; b = g.ball
        to = int(not g.over); still = g.rise == to
        if not still: g.rise = clamp(g.rise + (2 * to - 1) * dt / 0.4, 0.0, 1.0); self.view.place_sling(g.x, g.floor, round(48 * (1 - g.rise) ** 3))
        elif g.over: self.stop_game(True); return
        elif b.is_ == 'in': b.is_, b.vx, b.vy = 'flies', g.toss * 110.0, -420.0; self.view.show_ball(True); self.move_ball(g.x, g.floor - self.pouch)      # the slingshot is up: out hops the ball
        if slow:
            r = next((r for r in self.rooms if r.id == g.room), None)
            if not r or r.full: self.stop_game(True); return
            if r.bottom != g.floor: g.floor = r.bottom; self.view.place_sling(g.x, g.floor, 0)
            if not g.over and not self.watch and b.is_ in ('lies', 'flies') and now - g.touched > (self.go.ballAway or 90): self.stop_game(); return
        t = now - g.shot_at
        if b.is_ != 'loaded':      # the band snaps back and shakes
            if t < 0.6 and g.from_: k = 0.5 * math.exp(-7 * t) * math.cos(38 * t); self.set_band(-g.from_[0] * k, 38 + g.from_[1] * k)
            else: self.set_band(0, 37)
        g.fast = not still or b.is_ in ('flies', 'loaded') or t < 0.6
        if b.is_ == 'lies':
            if slow:      # its window moved or closed?
                top = self.desk.top_of(b.on.perch.window) if b.on.perch else (0, self.room_at(b.x, b.y).bottom)
                if not top or abs(top[1] - b.on.y) > 2: b.is_, b.on = 'flies', None
            return
        if b.is_ != 'flies': return
        if now >= g.perch_at: g.perch_at = now + 0.25; g.perches = self.perches()
        if b.on: b.vx *= math.exp(-1.8 * dt)
        else: b.vy += PULL * dt
        R, x, y = self.ball_r, b.x + b.vx * dt, b.y + b.vy * dt
        r, w = self.room_at(b.x, b.y), sign(b.vx); end = r.right if w > 0 else r.left
        if w and (x + w * R - end) * w > 0:      # the side of this screen: a wall, unless another screen goes on there
            q = self.room_at(end + w * 4, y)
            if q.id == r.id or q.full or y < q.all[1] or y + R > q.bottom + 2: x = end - w * R; b.vx *= -0.75
        r = self.room_at(x, y)
        if y - R < r.top: y = r.top + R; b.vy = abs(b.vy) * 0.5
        if b.on:      # over the edge, or lying still
            if b.on.perch:
                top = self.desk.top_of(b.on.perch.window) if slow else (0, b.on.y)
                if not b.on.perch.left <= x <= b.on.perch.right or not top or abs(top[1] - b.on.y) > 2: b.on = None
            elif abs(r.bottom - b.on.y) > 2: b.on = None
            if b.on and abs(b.vx) < 14: b.vx, b.is_ = 0.0, 'lies'
        elif b.vy > 0:      # did it pass the top of a window, or the floor, on its way down?
            hit = [(p.top, 0, p) for p in g.perches if p.left < x < p.right and b.y + R <= p.top + 3 and y + R >= p.top]
            if y + R >= r.bottom: hit.append((r.bottom, 1, None))
            if hit:
                top, _, p = min(hit, key=lambda h: h[:2])
                b.landed = True; y = top - R; b.vy *= -min(0.9, (self.go.ballBounce or 68) / 100); b.vx *= 0.9
                if b.vy > -130: b.vy = 0.0; b.on = Bag(perch=p, y=top, room=r)
        b.turn += b.vx * dt / R * 57.3; self.move_ball(x, y)
    def step_game(self, now, dt):      # what he does about the ball. True when he has done it; otherwise the rest of him goes on: your cursor, being petted, sitting.
        g = self.game; b = g.ball
        off = b.x - self.x; far = abs(off)
        if b.shot and self.act and self.act.leap and self.act.go and now - g.shot_at > 0.2 and math.hypot(off, b.y - self.y + self.mid) < 30 * self.size:      # got it, in the air
            b.shot, b.is_, b.on, b.vx, b.vy, b.hits, g.v = False, 'flies', None, 90.0 * sign(off), -260.0, 1, 0.0
        if b.is_ != 'loaded': g.ready = None
        if g.over or self.test_busy() or b.is_ in ('in', 'held') or (b.is_ != 'loaded' and b.hits >= 4): return False
        if self.doing('purr') and b.is_ != 'loaded' and not b.shot: return False      # you are petting him: the ball can wait
        if self.act or self.plan:
            if g.route and b.is_ != 'loaded': return False
            self.stop_plan(4)
        g.route, self.nap = False, False
        if self.side: return False      # first he comes down
        if b.is_ == 'loaded':      # on the slingshot: low on his front paws, his back end wiggling, until you let go
            self.wide_until = now + 0.4
            if (g.ready is None and far > 6 and not self.face(off < 0)) or not self.get_up(): return True
            if g.ready is None: g.ready = now; self.sound('chirp')
            t = now - g.ready
            self.set_beat(33); self.picture('stalk', part=0.8 * t if t < 0.5 else 0.4 + 0.275 * (1 - math.cos(3 * (t - 0.5)))); return True
        if b.shot: self.wide_until = now + 0.4
        if b.on and g.bat is None:      # it lies or rolls on something else than he stands on: over there first
            if not (self.from_ - 4 <= b.x <= self.to + 4 and self.on_same(b.on.perch)):
                if abs(b.vx) > 200: self.picture('sit'); return True
                g.tries += 1
                if g.tries > 6: b.hits = 99; return False
                g.route = True; self.route_to(b.on.perch, b.on.room, b.x, b.on.y); return False
        if g.bat is not None:      # a tap with his paw: it rolls off, and he goes after it again
            self.set_beat(16); self.picture('play')
            if self.pose != 'play': g.bat = now; return True
            t = (now - g.bat) * 1000 / self.cycle['play']
            if t > 0.45 and not g.knocked:
                g.knocked = True
                if far < 48 * self.size: hard = 2.4 if b.shot else 1; b.vx, b.vy, b.is_, b.on, b.shot = (-1 if self.flip else 1) * hard * self.dice(150, 260), -hard * 190.0, 'flies', None, False
                b.hits += 1
            if t >= 1: g.bat = None
            return True
        if not b.shot and not b.landed:      # it falls: he watches it until it hits something
            if far > 14 and not self.face(off < 0): return True
            self.picture('sit'); return True
        up, w, z = self.y - b.y, -1 if off < 0 else 1, self.size
        if b.shot and now >= g.leap_at and now - g.shot_at > 0.25 and 34 * z < far < 105 * z and 0 < up < 110 * z:
            g.leap_at, g.v = now + 1.1, 0.0
            self.set_plan(step('hop', leap=True, m=(b.x + b.vx * 0.3, min(self.y - 20, b.y)), w=w)); return False
        if far > 14 and not self.face(off < 0): g.v = 0.0; return True
        left = far - 25 * z; x = self.inside(self.x + w * max(0.0, left), 0.6)
        if left > 4 and abs(x - self.x) > 0.5:
            self.set_beat(16)
            if not self.get_up(): g.v = 0.0; return True
            top = 1.25 * self.go.runSpeed if b.shot else self.go.walkSpeed * (0.5 + 4 * min(1.0, left / 170))      # a dropped ball: he storms off, and gets slower the closer he is
            g.v = min(top, g.v + top / 0.2 * dt); by = min(abs(x - self.x), g.v * dt)
            self.x += w * by; self.step_paces('run' if b.shot else 'walk', by); self.moved(); return True
        g.v = 0.0
        if b.on: g.bat, g.knocked = now, False
        else: self.picture('sit')
        return True

    # ---- one moment of everything
    def tick(self):
        now = self.clock(); gap = now - self.last; dt = clamp(gap, 0.001, 0.05); self.last = now
        if self.close_at and now >= self.close_at:
            if self.view.cloud_hover(): self.close_at = now + 3
            else: self.set_cloud(False)
        slow = now >= self.look_at
        if slow:
            self.look_at = now + 0.6; self.update_rooms(); full = self.area().full
            if full and not self.drag:      # a film on his screen: over to another one, or away
                to = self.others()
                if to:
                    self.move_to(to[0]); full = False
                    if self.mood == 'idle': self.set_plan(step('go', by=160))
            if bool(full) != self.covered: self.covered = bool(full); self.show_cat()
        if self.dressing and (self.drag or not self.visible() or not any(s and s.do in ('exit', 'dress') for s in [self.act, *self.plan])): self.stop_costume()      # something else came first
        self.step_late()
        if not self.visible(): self.set_beat(250); return
        if self.game: self.step_toys(now, dt, slow)
        if self.drag: self.step_held(dt); return
        m = self.desk.mouse(); moved = math.hypot(m[0] - self.mouse[0], m[1] - self.mouse[1])
        self.mouse, self.mouse_speed = m, moved / max(0.01, gap)
        if moved > 2: self.mouse_at = now
        if len(self.plain.get('eyes') or []) == 2 and self.on_if('pupils'):      # something fast: his pupils open, and close again a moment after it stops
            if self.mouse_speed > (self.go.pupilSpeed or 2200) and 20 < moved < 1e5: self.wide_until = now + 1.2
            self.wide += sign((2 if now < self.wide_until else 1 if self.look[0] or self.look[1] else 0) - self.wide)
        self.step_watch(now)
        if not self.doing(*AIR): self.step_ledge(now, slow)
        following = self.follow and self.mood == 'idle'
        if self.side and not self.treat and not following and not self.test_busy() and (self.act or self.plan) and not self.win and moved > 0 and self.touch(): self.stop_plan()      # you came to the edge of the screen he is on: out of your way
        if self.side and not self.act and not self.plan and not (following and not self.open): self.plan.append(step('let'))      # nothing keeps him up there
        if self.busy and not self.act and not self.plan and now >= self.zoom_until:      # done: a moment's rest
            self.busy = False; self.set_through(False)
            if not self.tired: self.until = max(self.until, now + self.go.restMin * (0.4 + 0.6 * self.rnd.random()))
        blink = self.blink()
        if self.mood != 'idle':
            if (self.act or self.plan) and self.step_act(now, dt): return
            self.set_beat(self.pace('sit'))
            if not self.face(False) or self.step_gear(dt): return
            self.picture(self.seat('sit'), shut=blink, mouth=bool(self.mouth)); return
        if self.gear > 0:      # the call is over: headphones off first
            if self.side or self.doing(*AIR): self.gear = self.mic = 0.0
            elif self.step_gear(dt): return
        if slow: self.step_away(now)
        if self.away and self.nap and not self.act and not self.plan: self.set_beat(self.pace('nap')); self.picture('nap'); return
        if self.treat and self.step_treat(now, dt): return
        self.step_pet(now)
        if self.game and self.step_game(now, dt): return
        if self.follow and not self.treat: self.step_follow(now)
        if (self.act or self.plan or now < self.zoom_until) and self.step_act(now, dt): return
        self.set_beat(self.pace('sit'))
        if self.open: self.picture('sit', shut=blink); return
        if self.follow: self.set_beat(100); self.picture('sit', shut=blink); return
        if self.does.play and not self.calm and not self.still and not self.desk.blind and now >= self.play_after and moved > 6 and self.near() and not self.touch(): self.set_plan(step('play')); return
        if not self.game and self.may_pounce(now): self.start_pounce(); return
        if self.game: self.until = now + 4      # while you play he goes nowhere else
        if now >= self.until and not self.nap and self.touch(): self.until = now + 1.5      # never off just as you go to tap him
        if now >= self.until: self.choose_next()
        if self.act or self.plan: return
        if self.nap: self.picture('nap')
        else: self.picture('sit', shut=blink)
    def shift(self, dx, dy):      # what he was on his way to moved along with his window
        for s in [self.act, *self.plan]:
            if s and s.x is not None: s.x += dx
            if s and s.y is not None: s.y += dy
    def step_ledge(self, now, slow):      # he rides along when his window moves, and notices when it changes
        if self.side == 'wall' and self.win:      # on the side of a window
            w, was, e = self.desk.top_of(self.on), self.win, 0 if self.wall > 0 else 2
            if not w or self.y > w[3]:
                self.win, self.on = None, 0
                if not self.test_busy(): self.set_plan(step('let'), *([self.run_away(), pose('scare', 0.7)] if self.does.scare else []))
            elif w[e] != was[e] or w[1] != was[1]:
                dx, dy = w[e] - was[e], w[1] - was[1]
                self.win = w; self.x += dx; self.y += dy; self.shift(dx, dy); self.moved()
                if now - self.scared_at > 3:
                    self.scared_at = now
                    if self.does.fall and self.luck(self.go.fallChance): self.stop_plan()
            elif slow and not self.test_busy() and not self.side_seen(self.on, self.x, self.wall, (self.y,)): self.stop_plan()      # something is in front of it now
        elif self.side: return
        elif self.win:
            w, was = self.desk.top_of(self.on), self.win
            area = self.room_at(self.x + w[0] - was[0], w[1] - self.mid) if w else self.area()
            if not w or w[1] < area.top + self.tall * 0.8 or w[1] > area.bottom - 30:
                self.win, self.on = None, 0; self.from_, self.to = self.ground(area); self.start_scare(True)
            elif tuple(w[:3]) != tuple(was[:3]):
                dx = w[0] - was[0]
                self.win = w; self.x += dx; self.from_ += dx; self.to += dx + (w[2] - w[0]) - (was[2] - was[0]); self.y = w[1]
                self.x = self.inside(self.x, 0.6); self.shift(dx, w[1] - was[1]); self.moved()
                if self.mood == 'idle' and now - self.scared_at > 3: self.start_scare(False)
            elif slow:      # is something in front of him now?
                p = next((p for p in self.perches() if p.window == self.on and p.left <= self.x <= p.right), None)
                if p: self.from_, self.to = self.ends(p)
                else: self.set_plan(step('fall'))
        elif not self.act and not self.plan:
            floor = self.area().bottom
            if self.y < floor - 8: self.plan.append(step('fall'))
            elif self.y != floor: self.stand_on(None)      # the panel moved

    # ---- your hand: a tap opens or folds the cloud. A drag picks him up; he lands on whatever is under him when you let go.
    def pick_up(self, x, y):
        self.plan.clear(); self.act = None; self.stop_plan(); self.set_feet(); self.turn_at = self.rise_at = None
        self.from0 = (self.x, self.y - self.neck); self.y -= self.neck
        self.grip = self.swing = self.spin = self.pulled = 0.0; self.held_x, self.drag = self.x, True
        self.sound('meow')
        if self.mood == 'idle': self.set_cloud(False)
        self.carry(x, y)
    def carry(self, x, y):      # by the scruff of his neck. On the first moment he slides from where you touched him to where you hold him.
        self.hand = (x, y); r, g = self.room_at(x, y), self.grip
        x, y = max(r.left + self.rim, min(r.right - self.rim, x)), max(r.top + 22 * self.size, min(r.bottom - 51 * self.size, y))
        self.x, self.y = self.from0[0] + (x - self.from0[0]) * g, self.from0[1] + (y - self.from0[1]) * g
        self.set_lean(0, self.held_mid if self.has_held else self.scruff - self.mid); self.moved()
    def step_held(self, dt):      # he swings behind your hand like a pendulum
        self.set_beat(16); self.up = True
        if self.grip < 1: self.grip = min(1.0, self.grip + dt / 0.12); self.carry(*self.hand)
        pull = (self.x - self.held_x) / dt; self.held_x = self.x
        self.spin += (-60 * self.swing - 5 * self.spin - 0.09 * (pull - self.pulled)) * dt; self.pulled = pull
        self.swing = clamp(self.swing + self.spin * dt, -1.0, 1.0)
        if self.has_held: self.picture(self.seat('held'), part=0.5 + 0.499 * (-self.swing if self.flip else self.swing))
        else: self.picture('fall')
    def let_go(self):      # down he goes. From high up he lands, looks shocked, and washes as if nothing happened.
        if not self.drag: return
        self.drag = False; self.y += self.neck; self.set_lean(0, -self.mid); self.on, self.win = 0, None
        to = self.below(); land = to.top if to else self.area().bottom
        self.y = min(self.y + self.scruff - self.neck, land)
        proud = []      # in a costume he shows it off where you put him
        if self.wear != 'none' and self.mood == 'idle' and not self.calm: proud = [pose('hero', 1.5, once=True) if 'hero' in self.built['at'] else pose('play', 1.6)]
        high = land - self.y > 420
        after = proud if self.drop_kind() or (proud and not high) else [pose('scare', 0.7), *(proud or [pose('wash', 2 * self.cycle['wash'] / 1000)])] if high and self.does.scare else []
        self.set_plan(step('fall'), *after); self.play_after = self.clock() + 5
    def tap(self, twice=False):
        self.away = False
        if twice and self.mood == 'idle' and not self.calm and not self.desk.blind: self.set_follow(not self.follow); return      # twice: follow me, or stop
        slip = self.corner and self.does.fall and self.luck(self.go.fallChance)      # at a corner a tap can knock him off; the cloud opens all the same
        if slip: self.start_slip()
        elif not self.test_busy(): self.stop_plan(8)
        self.play_after = self.clock() + self.go.playPause
        self.set_cloud(not self.open, self.go.closeAfter if not self.open and self.mood == 'idle' else 0)
        if self.open and self.mood == 'idle' and not slip: self.start_meow()
    def go_climbing(self):
        self.stop_game()
        if self.mood != 'idle' or self.side or self.test_busy(): return
        self.set_cloud(False)
        if not self.win: self.start_wall(True)
        elif not self.start_wall(): self.set_plan(step('hop'), step('wall'))
    def set_still(self, still):
        self.still = still
        if still: self.follow = False; self.stop_game()
        self.stop_plan(30 if still else 2)

    # ---- following your cursor: he goes to whatever he can stand or hang on that is nearest to it, and waits beside it.
    def set_follow(self, on):
        if on and (self.calm or self.desk.blind): return
        self.follow, self.aim = on, None
        if on: self.still, self.tour = False, None; self.stop_game()
        if not self.test_busy(): self.stop_plan(4)
        if self.mood == 'idle':
            self.set_cloud(on)
            if on: self.close_at = self.clock() + 1.4
    def spots(self, m):      # every place he could be, with how far your cursor is from it. Near a wall or the ceiling only when you are close to it.
        gap, room, E, R = 0.85 * self.body, self.room_at(*m), self.edge, self.reach
        side, out = -1 if self.x + self.lx < m[0] else 1, []
        def spot(kind, key, l, t, y, p=None, far=None):
            x = m[0] + side * gap
            if not l + E <= x <= t - E: x = m[0] - side * gap
            out.append(Bag(kind=kind, key=key, x=max(l + E, min(t - E, x)), y=y, perch=p, room=room, far=math.hypot(max(0.0, l - m[0], m[0] - t), m[1] - (y - self.mid)) if far is None else far))
        if not room.full: spot('floor', ('floor', room.id), room.left, room.right, room.bottom)
        for p in self.perches():
            if self.room_at((p.left + p.right) / 2, p.top).full: continue
            spot('top', ('top', p.window, int(p.left / 40)), p.left, p.right, p.top, p)
            if self.does.walls and m[1] > p.top + R:
                for w in self.sides(p):
                    y = max(w.top + R, min(w.low, m[1]))
                    out.append(Bag(kind='side', key=('side', p.window, w.wall), x=w.x, y=y, wall=w.wall, perch=p, top=w.top, low=w.low, room=room, far=math.hypot(m[0] - w.x + w.wall * self.mid, m[1] - y)))
        if room.full or not self.does.walls: return out
        for w in self.walls(room):
            x = room.right if w > 0 else room.left; far = abs(m[0] - x)
            y = max(room.top + R, min(room.bottom - R, m[1]))
            if far < 160: out.append(Bag(kind='wall', key=('wall', room.id, w), x=x, y=min(room.bottom - R, y + gap) if far < self.tall else y, wall=w, room=room, far=far))
        if self.does.ceiling and m[1] - room.top < 110 and -2 not in self.open_sides(room) and self.walls(room): spot('ceiling', ('ceiling', room.id), room.left, room.right, room.top, far=m[1] - room.top)
        return out
    def place(self):      # where he is now, in the same words
        id_ = self.area().id
        if self.side == 'top': return 'ceiling', id_
        if self.side: return ('side', self.on, self.wall) if self.win else ('wall', id_, self.wall)
        return ('top', self.on) if self.win else ('floor', id_)
    def is_at(self, to):
        here = self.place()
        return to.key == here or (here[0] == 'top' and to.key[:2] == here and to.perch.left - 2 <= self.x <= to.perch.right + 2)
    def set_route(self, to):      # the steps from here to there. The last one goes on and on, until you move again.
        at, R, far = self.place(), self.reach, abs(to.x - self.x)
        v = self.act.v if self.doing('go', 'climb') else 0.0
        def dash(x): return step('go', x=x, free=True, run=True, v=v)
        if self.is_at(to):
            steps = [step('climb', y=to.y, v=v, fast=True) if to.kind in ('side', 'wall') else step('go', x=to.x, free=True, pace=4 * self.go.walkSpeed, v=v) if far < 260 else dash(to.x)]
        elif to.kind == 'side' and at == ('top', to.perch.window):
            steps = [dash(to.x + to.wall * R), step('bend', pose='pull', back=True, x=to.x, y=to.top, wall=to.wall), step('climb', y=to.y, fast=True)]
        elif to.kind == 'top' and at[:2] == ('side', to.perch.window):
            steps = [step('climb', y=self.win[1] + R, fast=True), step('bend', pose='pull', x=self.x, y=self.win[1], wall=self.wall), dash(to.x)]
        elif to.kind == 'ceiling' and at[0] == 'wall':
            steps = [step('climb', y=to.room.top + R, fast=True), step('bend', pose='over', x=self.x, y=to.room.top, wall=self.wall, through=True), dash(to.x)]
        elif self.side: steps = [step('let')]; self.aim = None      # down first, then on from there
        else:
            away, down = self.area().id != to.room.id, [step('hop')] if self.win else []
            if to.kind == 'top': steps = [step('hop', perch=to.perch), dash(to.x)]
            elif to.kind == 'side':
                steps = [*(self.way(to.room, True) if away else down), dash(to.x - to.wall * (R + 40 * self.size)),
                         step('hop', perch=to.perch, grab=to.wall, x1=to.x, y1=max(to.top + R + 10, min(to.low, self.area().bottom - 4 * R))), step('climb', y=to.y, fast=True)]
            elif to.kind == 'floor': steps = [*(self.way(to.room, True) if away else [step('hop')]), dash(to.x)]
            elif away: steps = self.way(to.room, True)
            else:      # up the wall of the screen, and along the ceiling
                r, walls = to.room, self.walls(to.room)
                w = to.wall or (walls[0] if len(walls) == 1 else 1 if self.mouse[0] > (r.left + r.right) / 2 else -1)
                x = r.right if w > 0 else r.left
                steps = [*down, dash(x - w * R), step('bend', pose='mount', x=x, y=r.bottom, wall=w, through=True), step('climb', y=to.y if to.wall else r.top + R, fast=True)]
                if not to.wall: steps += [step('bend', pose='over', x=x, y=r.top, wall=w, through=True), dash(to.x)]
        self.act, self.plan[:] = None, [*steps, step('stay')]
    def step_follow(self, now):      # five times a second: is another place nearer to your cursor, or has it moved along this one?
        if self.dressing or self.test_busy() or self.doing('pose') or (self.plan and self.plan[0].do in ('pose', 'fall', 'let')) or now < self.aim_at or self.open: return
        self.aim_at, m, old = now + 0.2, self.mouse, self.aim
        if self.act and old and old.m == m and now - old.at < 2: return
        all_ = self.spots(m)
        if not all_: return
        best = min(all_, key=lambda s: s.far)
        same = next((s for s in all_ if (s.key == old.key if old else self.is_at(s))), None)
        if same and best.far > same.far - 60: best = same      # a little nearer is no reason to jump
        elif self.mouse_speed > 1500 and self.act: return      # you are still on your way somewhere
        best.m, best.at, here = m, now, self.is_at(best)
        up_wall = best.kind in ('side', 'wall')
        gone = abs(self.y - best.y) > 14 if up_wall else abs(m[0] - self.x) > 1.5 * self.body or (self.side and self.touch())
        self.aim = best
        if here and self.doing('stay') and not gone: return
        if old and old.key == best.key and not here and (self.act or self.plan):      # still going there: only the end of the way has moved
            last = [s for s in [self.act, *self.plan] if s and s.do in ('go', 'climb')][-1:]
            if last and last[0].do == 'go' and not up_wall: last[0].x = best.x
            elif last and last[0].do == 'climb' and up_wall: last[0].y = best.y
            return
        self.set_route(best)
    def resize(self, size):      # bigger or smaller on the spot: his feet stay where they are. From a wall, the ceiling or the air he drops to what is below.
        if size == self.size or self.drag: return
        loose = self.side or self.test_busy()
        if loose: self.set_feet()
        self.act = self.turn_at = self.rise_at = self.aim = None
        self.stop_game(True); self.set_sizes(size); self.set_lean(0, -self.mid); self.stop_plan(4)
        r, self.shown = self.area(), None
        if self.win and self.y - self.tall * 0.8 < r.top: loose = True      # too big now for the room over this window
        if loose:
            self.on, self.win, (self.from_, self.to) = 0, None, self.ground(r)
            self.y, self.x = max(r.top + self.tall, min(r.bottom, self.y)), max(r.left + self.rim, min(r.right - self.rim, self.x)); self.set_plan(step('fall'))
        else: self.x = self.inside(self.x, 0.6)
        if self.pose: self.show_frame(self.pose, self.pose, 0)
        self.moved()


def read_design(html):
    """The norton-data block of norton.html, checked: someone else's norton.html may only ever be data. Raises ValueError."""
    import json
    m = re.search(r'<script type="application/json" id="norton-data">\s*(.*?)\s*</script>', html, re.S)
    if not m: raise ValueError('norton.html has no norton-data block')
    d = json.loads(m.group(1))
    try:
        if not d['built'].get('sheet'): raise ValueError('open norton.html and press Save to the app once')
        for n, c in d['color'].items():
            if not re.fullmatch('#[0-9a-fA-F]{6}', str(c)): raise ValueError(f'not a colour: {n}')
        for g in 'motion', 'size':
            for n, v in d[g].items():
                if isinstance(v, bool) or not isinstance(v, (int, float)) or v < 0: raise ValueError(f'{n} needs a number')
        for n in 'title', 'words':
            if isinstance(d['type'][n], bool) or not isinstance(d['type'][n], (int, float)) or d['type'][n] < 1: raise ValueError(f'{n} needs a number')
        if not re.fullmatch('[a-zA-Z0-9 ,-]+', d['type']['family']): raise ValueError('a font can only have letters, numbers, spaces and commas in its name')
        if not 1 <= d['look']['size'] <= 8: raise ValueError('his size has to be 1 to 8')
        for p in 'sit walk run jump play lick wash nap stretch scare fall rise turn swivel mount climb cling pull over ceil hang drop'.split():
            if p not in d['built']['at'] or not d['built']['pin'].get(p) or not d['pose'].get(p, {}).get('frames', 0) >= 1: raise ValueError(f'the pose {p} is missing')
        for s in 'idle deaf starting listening talking muted mutedTalking folded foldedMuted failed'.split():
            if not d['state'].get(s, {}).get('line'): raise ValueError(f'the words for {s} are missing')
        if not re.fullmatch("[a-zA-Z' ,]*[a-zA-Z][a-zA-Z' ,]*", d['does']['phrases']): raise ValueError('wake phrases can only use letters')
    except (KeyError, TypeError, AttributeError) as e: raise ValueError(f'something is missing in norton.html: {e}')
    return d


def read_wear(html, id_):
    """One costume block of norton.html: its numbers, and two pictures as base64 text (the film, the drawings; either can be empty)."""
    import json
    i = html.find(f'id="norton-wear-{id_}"')
    if i < 0: raise ValueError(f'norton.html has no drawings for {id_}. Open it and press Save to the app')
    l = html[i:html.index('</script>', i)].replace('\r', '').split('\n') + ['', '', '']
    return json.loads(l[1]), l[2], l[3]
