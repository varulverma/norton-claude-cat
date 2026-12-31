"""Makes the sounds of Norton's costumes. Every one is made from noise and sine waves here, nothing is recorded or downloaded.
Run: python make-costumes.py   (needs numpy). It writes the WAV files next to itself.

come-*  the soundtrack of one costume show, from the first puff of the cloud. Its times are the times in film() in norton.html:
        change that film and these have to follow. A film starts with CLIP.change = .85 seconds of cloud.
others  <what he wears>-<what he does>: swing (you carry him), fall, land, jump, show (he shows it off).
"""
import os, wave
import numpy as np

SR, HERE = 32000, os.path.dirname(os.path.abspath(__file__))
rng = np.random.default_rng(9)
T = lambda s: np.arange(int(s * SR)) / SR
line = lambda s, *p: np.interp(T(s), [a for a, _ in p], [b for _, b in p])      # (time, value) points, joined up


def tone(freq, s, vib=0, rate=6):
    f = np.broadcast_to(np.asarray(freq, float), (int(s * SR),)) * (1 + vib * np.sin(2 * np.pi * rate * T(s)))
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def air(s, freq, wide=.5):
    """Noise through a band that can move. freq: a number or (time, Hz) points. wide: in octaves."""
    n, N, H = int(s * SR), 1024, 256
    x, out, win = rng.standard_normal(n + 2 * N), np.zeros(n + 2 * N), np.hanning(N)
    bins = np.log2(np.maximum(np.fft.rfftfreq(N, 1 / SR), 20))
    pts = freq if isinstance(freq, list) else [(0, freq)]
    for i in range(0, n + N, H):
        f = np.interp((i - N / 2) / SR, [a for a, _ in pts], [b for _, b in pts])
        out[i:i + N] += np.fft.irfft(np.fft.rfft(x[i:i + N] * win) * np.exp(-((bins - np.log2(f)) / wide) ** 2)) * win
    out = out[N:N + n]
    return out / (np.abs(out).max() + 1e-9)


def hit(s, decay, attack=.003):
    t = T(s)
    return np.minimum(1, t / attack) * np.exp(-t / decay) * np.minimum(1, (s - t) / .01)


class Track:
    def __init__(self, s): self.x = np.zeros(int(s * SR))
    def add(self, at, y, vol=1.):
        i = int(at * SR); y = y[:max(0, len(self.x) - i)]; self.x[i:i + len(y)] += y * vol; return self
    def save(self, name, peak):
        x = np.tanh(self.x * 1.1); x *= 10 ** (peak / 20) / np.abs(x).max()
        k = int(.03 * SR); x[-k:] *= np.linspace(1, 0, k)
        with wave.open(os.path.join(HERE, name + '.wav'), 'wb') as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype('<i2').tobytes())


# ---- the building blocks
def puff(s=.5, f=700): return air(s, [(0, f), (s, f * .45)], .9) * hit(s, s * .35, .05)
def whoosh(s=.35, lo=500, hi=1800): return air(s, [(0, lo), (s * .45, hi), (s, lo * .8)], .55) * np.sin(np.pi * T(s) / s) ** 1.6
def thump(f=90, s=.3): return tone(line(s, (0, f * 1.9), (.05, f), (s, f * .75)), s) * hit(s, s * .28) + .25 * air(s, 500, .9) * hit(s, .03)
def bell(f, s=.7, decay=.2): return sum(a * tone(f * m, s) * hit(s, decay / d) for m, a, d in [(1, 1, 1), (2.76, .3, 2), (5.4, .12, 4)])
def steel(f, s=1., decay=.35): return sum(a * tone(f * m, s) * hit(s, decay * d, .001) for m, a, d in [(1, .6, 1), (1.51, .5, .8), (2.27, .5, .6), (2.31, .35, .6), (3.43, .3, .4), (4.96, .2, .25)]) + .3 * air(s, 6000, .5) * hit(s, .012, .001)
def scrape(s, a=2600, b=6500): return air(s, [(0, a), (s, b)], .3) * line(s, (0, 0), (.03, .6), (s * .85, 1), (s, 0)) * (.75 + .25 * tone(70, s)) + .12 * tone(line(s, (0, a), (s, b)), s) * line(s, (0, 0), (s * .8, 1), (s, 0))
def clink(n=3, gap=.05, f=2100, s=.12): 
    t = Track(n * gap + s + .05)
    for i in range(n): t.add(i * gap * rng.uniform(.8, 1.2), steel(f * rng.uniform(.8, 1.3), s, .03), rng.uniform(.5, 1))
    return t.x
def rattle(n=5, gap=.035):      # lacquered plates on cords: dry and woody
    t = Track(n * gap + .15)
    for i in range(n): t.add(i * gap * rng.uniform(.8, 1.2), air(.07, rng.uniform(900, 1900), .3) * hit(.07, .014, .001) + .5 * tone(rng.uniform(500, 800), .07) * hit(.07, .012, .001), rng.uniform(.5, 1))
    return t.x
def flap(n=2, gap=.11):
    t = Track(n * gap + .2)
    for i in range(n): t.add(i * gap, air(.16, [(0, 450), (.05, 900), (.16, 300)], .7) * hit(.16, .045, .012), 1 - .25 * i)
    return t.x
def jet(s, *power):      # an engine: noise that opens up and a rumble below it. power: (time, 0 to 1)
    p = line(s, *power); f = [(a, 350 + 1100 * b) for a, b in power]
    crackle = np.convolve(rng.standard_normal(int(s * SR)), np.ones(90) / 90, 'same'); crackle = 1 + crackle / np.abs(crackle).max() * .5
    return (air(s, f, .9) * .8 + .45 * tone(60 + 60 * p, s) + .2 * tone(121 + 122 * p, s)) * p * crackle
def hum(s, freq, loud, rate=7): return (tone(line(s, *freq), s, .035, rate) + .35 * tone(line(s, *freq) * 2.01, s, .035, rate) + .15 * tone(line(s, *freq) * 3, s)) * line(s, *loud) * .6
def spark(t, at, notes=(1568, 2093, 2637), vol=.35, gap=.06):
    for i, f in enumerate(notes): t.add(at + i * gap, bell(f, .6, .16), vol)
def beep(f=1250, s=.09): return (tone(f, s) + .2 * tone(f * 2, s)) * np.minimum(1, np.minimum(T(s), s - T(s)) / .006)
def radio(t, at, vol=.3): t.add(at, air(.3, 2200, .5), vol * .25).add(at + .06, beep(), vol).add(at + .19, beep(1660), vol)


# ---- the shows
def come(length, gone):      # the cloud closes, with a little magic in it, and drifts apart
    t = Track(length)
    for i in range(4): t.add(i * .09, puff(.45, 600 + 90 * i), .5)
    for i, f in enumerate((1046, 1318, 1568, 2093)): t.add(.2 + i * .13, bell(f, .5, .13), .16)
    return t.add(.85 + gone, puff(.7, 900), .3)

t = come(3.15, .1)                                     # walk: he just walks back
for i in range(5): t.add(1.18 + i * .21, thump(150, .09), .22)
spark(t, 2.45); t.save('come-walk', -9)

t = come(4.95, .45)                                    # loop: the jetpack sputters, takes off, flies his loop and lands
for i in range(6): t.add(.9 + i * .1, jet(.09, (0, .2), (.03, .75), (.09, 0)), .7)
t.add(1.45, jet(2.45, (0, .2), (.12, 1), (.5, .75), (.8, .5), (1.15, .85), (1.5, .55), (1.85, .8), (2.2, .4), (2.45, 0)), .85)
t.add(1.5, whoosh(.5, 400, 2200), .5).add(2.45, whoosh(.45, 500, 1500), .35).add(3.7, thump(85), .9).add(3.72, puff(.5, 600), .45)
spark(t, 4.25, (1318, 1568, 2093, 2637)); t.save('come-loop', -8)

t = come(6.05, .05)                                    # float: down from the sky, three moon hops, and a flag
t.add(1.35, hum(1.85, [(0, 880), (1.85, 330)], [(0, 0), (.3, .5), (1.5, .4), (1.85, 0)], 5), .45).add(1.35, air(1.9, [(0, 1500), (1.9, 500)], .5) * line(1.9, (0, 0), (.4, .6), (1.9, 0)), .3)
for at, v in ((3.2, .9), (4.05, .6), (4.65, .4)): t.add(at, thump(70, .35), v).add(at, puff(.4, 500), v * .5)
for at, s, f in ((3.24, .75, 300), (4.09, .5, 380)): t.add(at, hum(s, [(0, f), (s / 2, f * 1.7), (s, f)], [(0, 0), (.08, .5), (s, 0)], 5), .32)
t.add(5.14, whoosh(.17, 900, 2500), .4).add(5.31, thump(190, .16), .8).add(5.36, flap(2), .4); radio(t, 5.62, .32); t.save('come-float', -8)

t = come(5.95, .05)                                    # ship: down its own beam of light, and the lid pops
t.add(1.3, hum(1.9, [(0, 620), (1.0, 420), (1.85, 210)], [(0, 0), (.3, .8), (1.6, .8), (1.9, .3)]), .6)
for i in range(7): t.add(1.4 + i * .2, bell(2637 - i * 170, .3, .07), .1)
t.add(3.15, thump(75, .4), .95).add(3.17, puff(.6, 700), .5).add(3.2, hum(.5, [(0, 210), (.5, 70)], [(0, .5), (.5, 0)]), .5).add(3.45, beep(1500, .07), .25).add(3.55, beep(1500, .07), .25)
t.add(3.98, tone(line(.09, (0, 300), (.09, 900)), .09) * hit(.09, .05), .8).add(4.0, puff(.3, 1500), .4)
spark(t, 4.4, (1568, 2093, 2637), .3, .15); t.save('come-ship', -8)

def leap(t, jump):      # crouch, a long jump, a heavy landing
    return t.add(jump, whoosh(.7, 350, 1200), .55).add(jump + .1, flap(4, .13), .4).add(jump + .75, thump(62, .5), 1.1).add(jump + .76, puff(.7, 500), .55)
t = come(5.65, 1.35)                                   # leap: his sword falls into the floor, he jumps in after it and holds it up
t.add(.9, tone(line(.7, (0, 1500), (.7, 700)), .7) * line(.7, (0, 0), (.6, .5), (.7, 0)), .25).add(1.25, whoosh(.36, 900, 3200), .6).add(1.6, steel(520, 1.0, .3), .6).add(1.6, thump(80), .7)
leap(t, 2.3).add(3.06, clink(4), .4).add(3.5, scrape(.4), .45).add(3.93, steel(1180, 1.5, .5), .6); spark(t, 4.0, (1568, 2093, 2637, 3136), .22); t.save('come-leap', -8)
t = come(4.6, .3); leap(t, 1.25); spark(t, 2.9, (1318, 1568, 2093, 2637)); t.save('come-hop', -8)      # the same without a sword

t = come(6.45, .15)                                    # mist: footsteps in the fog, one cut, petals
t.add(.6, air(2.6, [(0, 300), (1.2, 520), (2.6, 350)], .5) * line(2.6, (0, 0), (.7, .8), (1.8, .8), (2.6, 0)), .35)
for i in range(4): t.add(1.4 + i * .25, rattle(2, .03), .2).add(1.4 + i * .25, thump(120, .1), .25)
t.add(2.45, bell(3136, .5, .12), .3).add(2.84, scrape(.1, 3500, 7000), .6).add(2.88, whoosh(.3, 1200, 5200), 1.1).add(2.93, steel(1500, 1.3, .4), .42)
for i, (f, at) in enumerate(((784, 3.57), (932, 3.85), (1046, 4.15), (1397, 4.5))): t.add(at, bell(f, 1.0, .3), .22)      # like a koto, far away
t.add(3.2, air(2.2, [(0, 1100), (2.2, 600)], .5) * line(2.2, (0, 0), (.6, .4), (2.2, 0)), .2).add(4.86, scrape(.1, 5000, 2600), .25).add(4.96, steel(1900, .3, .04), .5).add(4.96, thump(240, .08), .5); t.save('come-mist', -8)

# ---- the small ones
def one(s, *parts):
    t = Track(s)
    for p in parts: t.add(*p)
    return t

one(.45, (0, jet(.4, (0, .1), (.08, .9), (.4, 0)))).save('jet-swing', -13)
one(.45, (0, jet(.42, (0, .4), (.05, 1), (.42, 0)))).save('jet-jump', -13)
one(2.0, (0, jet(2.0, (0, .3), (.6, .4), (1.4, .9), (2.0, .7)))).save('jet-fall', -11)
one(.45, (0, thump(95), .9), (.02, puff(.4, 600), .5)).save('jet-land', -11)
t = one(.9, (0, jet(.3, (0, .2), (.06, .8), (.3, 0)), .6)); spark(t, .3, (1318, 1568, 2093)); t.save('jet-show', -11)
one(.4, (0, hum(.4, [(0, 330), (.2, 560), (.4, 330)], [(0, 0), (.1, .8), (.4, 0)], 9))).save('ship-swing', -14)
one(.4, (0, hum(.4, [(0, 240), (.4, 620)], [(0, 0), (.06, .8), (.4, 0)], 9))).save('ship-jump', -14)
one(2.0, (0, hum(2.0, [(0, 520), (2.0, 230)], [(0, 0), (.15, .8), (2.0, .7)]))).save('ship-fall', -13)
one(.45, (0, thump(80, .35), .9), (.02, hum(.4, [(0, 220), (.4, 90)], [(0, .6), (.4, 0)]), .5)).save('ship-land', -11)
one(.6, (0, beep(1046, .1), .5), (.14, beep(1568, .1), .5), (.28, beep(1318, .16), .5)).save('ship-show', -14)
one(.45, (0, air(.42, [(0, 700), (.2, 1300), (.42, 600)], .5) * np.sin(np.pi * T(.42) / .42) ** 1.5)).save('space-swing', -15)
one(2.7, (0, hum(2.7, [(0, 760), (2.7, 330)], [(0, 0), (.3, .5), (2.3, .4), (2.7, .1)], 5), .7), (0, air(2.7, [(0, 1300), (2.7, 500)], .5) * line(2.7, (0, 0), (.4, .5), (2.7, .2)), .4)).save('space-fall', -13)
one(.45, (0, thump(70, .35), .9), (.01, puff(.4, 480), .5)).save('space-land', -12)
t = Track(.55); radio(t, 0, .5); t.save('space-show', -14)
one(.4, (0, flap(2)), (.05, clink(3), .35)).save('metal-swing', -12)
one(.5, (0, thump(85), .9), (.01, clink(5, .04), .6)).save('metal-land', -10)
one(.4, (0, rattle(6)), (0, whoosh(.3), .3)).save('plates-swing', -12)
one(.45, (0, thump(95), .8), (.01, rattle(7, .03), .8)).save('plates-land', -10)
one(.45, (0, flap(3))).save('cape-swing', -12)
one(1.5, (.1, scrape(.5), .5), (.62, steel(1180, .88, .35), .7)).save('sword-show', -10)
one(1.4, (.15, scrape(.35, 3500, 7500), .6), (.45, whoosh(.2, 1500, 5000), .5), (.58, steel(1560, .8, .3), .5)).save('katana-show', -10)
t = Track(.8); spark(t, .1, (1318, 1568, 2093)); t.save('star-show', -13)
