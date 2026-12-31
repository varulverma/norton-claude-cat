"""Norton's windows, buttons and menu, in GTK 3 on X11. Started by norton.py."""
import base64
import io
import math
import os
import signal
import subprocess
import sys
import threading
import time

import cairo
import gi
gi.require_version('Gtk', '3.0'); gi.require_version('Gdk', '3.0'); gi.require_version('PangoCairo', '1.0')
from gi.repository import Gdk, GLib, Gtk, Pango, PangoCairo      # noqa: E402

import agents      # noqa: E402
import norton      # noqa: E402
from calls import VOICE, is_app, open_app      # noqa: E402
from cat import Bag, Cat, read_design, read_wear, step      # noqa: E402
from desk import Desk      # noqa: E402

B = Gdk.EventMask


def rgb(c): return tuple(int(c[i:i + 2], 16) / 255 for i in (1, 3, 5))
def mix(a, b, p): return '#' + ''.join(f'{int(int(a[i:i + 2], 16) + (int(b[i:i + 2], 16) - int(a[i:i + 2], 16)) * p + 0.5):02X}' for i in (1, 3, 5))
def picture(data): return cairo.ImageSurface.create_from_png(io.BytesIO(base64.b64decode(data)))
def disc(x, y, n): c = (n - 1) / 2; return abs(x - c) ** 3.2 + abs(y - c) ** 3.2 <= (c + 0.3) ** 3.2
def button_rows(n): return [''.join('.' if not disc(x, y, n) else 'F' if disc(x - 1, y, n) and disc(x + 1, y, n) and disc(x, y - 1, n) and disc(x, y + 1, n) else 'B' for x in range(n)) for y in range(n)]
def outlined(rows, low):      # a drawing with a dark line round it, and another colour for its lower half
    w = len(rows[0]) + 2; m = ['.' * w] + [f'.{r}.' for r in rows] + ['.' * w]
    def near(x, y): return any(0 <= x + i < w and 0 <= y + j < len(m) and m[y + j][x + i] == '#' for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1)))
    return [''.join(('#' if y < (len(m) - 1) / 2 else low) if m[y][x] == '#' else 'B' if near(x, y) else '.' for x in range(w)) for y in range(len(m))]
def pixels(ctx, rows, inks):      # rows of letters, one colour for each letter
    ctx.set_antialias(cairo.ANTIALIAS_NONE)
    for k, c in inks.items():
        ctx.set_source_rgb(*rgb(c))
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                if ch == k: ctx.rectangle(x, y, 1, 1)
        ctx.fill()


class Overlay(Gtk.Window):
    """A clear window over everything else. It takes clicks only where touch() says, and never the keyboard."""
    def __init__(self, title, paint=None):
        super().__init__(type=Gtk.WindowType.POPUP, title=title)
        self.set_app_paintable(True); self.set_accept_focus(False); self.set_keep_above(True); self.set_resizable(True)
        see = self.get_screen().get_rgba_visual()
        if see: self.set_visual(see)
        self.paint, self.region, self.box = paint, None, (1, 1)
        self.set_default_size(1, 1); self.connect('draw', self.draw_all); self.connect('realize', lambda *_: self.apply())
    def draw_all(self, _, ctx):
        ctx.save(); ctx.set_operator(cairo.OPERATOR_SOURCE); ctx.set_source_rgba(0, 0, 0, 0); ctx.paint(); ctx.restore()
        if self.paint: ctx.save(); self.paint(ctx); ctx.restore()
        return False
    def fit(self, w, h):
        w, h = max(1, int(w)), max(1, int(h))
        if (w, h) != self.box: self.box = w, h; self.set_size_request(w, h); self.resize(w, h)
    def put(self, x, y): self.move(int(x), int(y))
    def touch(self, region, shape=None):      # region: where it takes clicks. shape: what can be seen of it, for a desktop without see-through windows
        self.region, self.shape = region, shape; self.apply()
    def apply(self):
        w = self.get_window()
        if not w or self.region is None: return
        w.input_shape_combine_region(self.region, 0, 0)
        if not self.get_screen().is_composited(): w.shape_combine_region(self.shape if getattr(self, 'shape', None) is not None else self.region, 0, 0)
    def up(self):
        w = self.get_window()
        if w and self.get_visible(): w.raise_()


class Say(Gtk.DrawingArea):
    """A line of his words, without a box behind it: the same words in the dark, up to two of his pixels out on every side, keep them readable."""
    def __init__(self, app, wide=0, bold=False):
        super().__init__(); self.app, self.text, self.wide, self.bold = app, '', wide, bold; self.connect('draw', self.paint)
    def layout(self):
        k, d = self.app.cloud_k, self.app.D; l = self.create_pango_layout(self.text)
        f = Pango.FontDescription(); f.set_family(d['type']['family'] + ', sans'); f.set_absolute_size(d['type']['words' if self.wide else 'title'] * k * Pango.SCALE)
        if self.bold: f.set_weight(Pango.Weight.BOLD)
        l.set_font_description(f); l.set_alignment(Pango.Alignment.CENTER)
        o = cairo.FontOptions(); o.set_antialias(cairo.ANTIALIAS_NONE); PangoCairo.context_set_font_options(l.get_context(), o); l.context_changed()
        if self.wide: l.set_width(int(self.wide * k * Pango.SCALE)); l.set_wrap(Pango.WrapMode.WORD_CHAR)
        return l
    def set(self, text):
        self.text = text; w, h = self.layout().get_pixel_size(); r = 4 * self.app.cloud_px
        self.set_size_request((int(self.wide * self.app.cloud_k) if self.wide else w) + r, h + r); self.get_accessible().set_name(text); self.queue_draw()
    def paint(self, _, ctx):
        l, p = self.layout(), self.app.cloud_px; w = l.get_pixel_size()[0]; c = self.app.D['color']
        x0 = 2 * p if self.wide else (self.get_allocated_width() - w) // 2
        ctx.set_source_rgb(*rgb(c['border']))
        for x in range(-2, 3):
            for y in range(-2, 3):
                if (x or y) and abs(x * y) < 4: ctx.move_to(x0 + x * p, 2 * p + y * p); PangoCairo.show_layout(ctx, l)
        ctx.set_source_rgb(*rgb(c['cloud'])); ctx.move_to(x0, 2 * p); PangoCairo.show_layout(ctx, l)
        return False


class App:
    def __init__(self, html, design, fresh):
        for k in 'GDK_BACKEND', 'GDK_SCALE': os.environ.pop(k, None)      # GTK has read them by now, and the apps he opens should not get them
        GLib.set_prgname('norton-cat'); GLib.set_application_name('Norton')
        self.html, self.D, self.fresh, self.again = html, design, fresh, False
        set_ = Gtk.Settings.get_default(); dpi = set_.get_property('gtk-xft-dpi') / 1024
        try: self.scale = float(os.environ['NORTON_SCALE'])
        except (KeyError, ValueError): self.scale = max(1.0, round((dpi if dpi > 0 else 96) / 96 * 4) / 4)
        self.scale = max(0.5, min(5.0, self.scale))
        calm = not set_.get_property('gtk-enable-animations')      # animations are switched off in your desktop: he sits still
        self.app = VOICE.get(design['does'].get('voice'), VOICE['claude'])
        self.phrases = [p.strip() for p in design['does']['phrases'].lower().split(',') if p.strip()]
        self.words_for = {**{k: self.fill(v) for k, v in norton.MENU.items()}, **{k: self.fill(v) for k, v in (design.get('menu') or {}).items()}, 'none': norton.MENU['none'], 'boot': 'Start when I log in'}
        self.base, self.full_px = design['look']['size'], norton.whole(design['look']['size'] * self.scale)
        try: zoom = max(0.5, min(3.0, float(norton.kept('size.txt', '100')) / 100))
        except ValueError: zoom = 1.0
        self.px = norton.whole(self.full_px * zoom)
        # his drawings, and his costumes: each has drawings of its own and a film of how he comes back in it. Only the one he wears is loaded
        b = design['built']; self.plain = self.sheet = picture(b['sheet']); self.eyes = self.plain_eyes = [picture(e) for e in b.get('eyes') or [] if e]
        gaze = b.get('gaze') or {}; self.gaze, self.gaze_w, self.gaze_h = picture(gaze['sheet']) if gaze.get('sheet') else None, gaze.get('w', 7), gaze.get('h', 7)
        if not self.gaze: b.pop('gaze', None)
        self.costumes = {k: str(v['name']).strip() for k, v in (design.get('costume') or {}).items() if k != 'none' and k.isalnum() and str(v.get('name', '')).strip()}
        self.cell, self.masks, self.load, self.reel, self.now_shown = (b['w'], b['h']), {}, None, None, (0, False, 0, 0, None)

        self.catwin, self.cloudwin, self.filmwin = Overlay('Norton', self.paint_cat), Overlay("Norton's buttons"), Overlay('Norton comes back', self.paint_film)
        self.fishwin, self.slingwin, self.ballwin = Overlay('A treat', self.paint_fish), Overlay('A slingshot', self.paint_sling), Overlay('A ball', self.paint_ball)
        for w in self.filmwin, self.slingwin: w.touch(cairo.Region())
        for w in self.catwin, self.cloudwin, self.fishwin, self.ballwin:
            w.add_events(B.BUTTON_PRESS_MASK | B.BUTTON_RELEASE_MASK | B.BUTTON_MOTION_MASK | B.ENTER_NOTIFY_MASK | B.LEAVE_NOTIFY_MASK)
            w.connect('enter-notify-event', self.over, w, True); w.connect('leave-notify-event', self.over, w, False)
        for w in self.catwin, self.fishwin, self.ballwin: w.connect('realize', lambda w: w.get_window().set_cursor(Gdk.Cursor.new_from_name(w.get_display(), 'pointer')))
        self.catwin.connect('grab-broken-event', self.cat_lost); self.catwin.connect('button-press-event', self.cat_down); self.catwin.connect('motion-notify-event', self.cat_move); self.catwin.connect('button-release-event', self.cat_up)
        self.cursor_in, self.press, self.twice, self.dragged, self.menu = set(), None, False, False, None

        self.desk = Desk(self.scale, self.monitors, norton.WAYLAND)
        self.volume, self.sounds, self.rooms_seen = 0, None, 0
        self.cloud_ready = self.cloud_on = False
        self.fish_rows = outlined(design['icon']['fish'], 'w') if design['icon'].get('fish') else None
        self.bitten, self.bite_left, self.band_at, self.rise, self.spin = 0, False, (0, 37), 48, 0
        self.news_from = agents.News(design['motion'].get('newsAfter', 20))
        c = design['color']; self.ink = dict(B=c['border'], R=c.get('ball', '#E8503A'), W=c['cloud'], T=c.get('wood', '#A9683A')); self.ink['D'], self.ink['S'] = mix(self.ink['R'], c['border'], 0.28), mix(self.ink['T'], c['border'], 0.32)
        self.cat = Cat(design, self.desk, self, self.px / self.scale, costumes=self.costumes, calm=calm)
        self.sounds = norton.Sounds(self.cat.rnd); self.read_volume()
        self.build_cloud(); self.fit_all(); self.drag_with(self.fishwin, self.cat.take_fish, lambda x, y: self.cat.move_fish(x, y + 14) if self.cat.treat and self.cat.treat.is_ == 'held' else None, self.cat.drop_fish)
        self.drag_with(self.ballwin, self.cat.grab_ball, self.cat.drag_ball, self.cat.drop_ball)
        id_ = norton.kept('costume.txt', 'none')
        if id_ in self.costumes: self.put_on(id_)      # what he wore last time, without the show
        self.cat.picture('sit')
        if fresh: norton.keep('last-good.json', self.data_block(html))      # it can be read and drawn: this is the look he keeps when a later one is broken

        # calls, the wake phrase, and the rest
        self.link = self.ears = None; self.starting = self.live = self.muted = self.audio = self.linked = False
        self.said, self.said_id, self.said_at, self.quiet_at, self.show_words = None, '', 0, 0, bool(design['does'].get('captions')) and bool(self.app.get('spoken'))
        self.on, self.hearing, self.deaf_for, self.retry_at, self.call_by, self.link_at = True, False, 0, 0, 0, 0
        self.can_hear = (norton.VOICE_DIR / 'bin/python').exists()
        self.cat.calls = norton.kept('calls.txt', 'on') != 'off'
        self.meter = norton.Loudness(self.app['match'])
        self.tray = self.tray_look = self.state_was = None; self.file_at = self.news_at = 0; self.time = self.file_time()
    @staticmethod
    def data_block(html): i = html.index('<script type="application/json" id="norton-data">'); return html[i:html.index('</script>', i) + 9]
    def fill(self, s): return str(s).replace('{name}', str(self.D['look']['name'])).replace('{app}', self.app['name']).replace('{phrase}', self.phrases[0].title())
    def file_time(self):
        try: return norton.DESIGN.stat().st_mtime
        except OSError: return None

    # ---- the screens
    def monitors(self):
        d = Gdk.Display.get_default(); main = d.get_primary_monitor(); out = []
        for i in range(d.get_n_monitors()):
            m = d.get_monitor(i); a, w = m.get_geometry(), m.get_workarea()
            if a.width < 1 or a.height < 1: continue
            out.append((f'{m.get_model() or ""} {i}', m == main or (main is None and i == 0), (a.x, a.y, a.x + a.width, a.y + a.height), (w.x, w.y, w.x + w.width, w.y + w.height)))
        return out or [('none', True, (0, 0, 1280, 720), (0, 0, 1280, 720))]
    def over(self, _, e, win, on):
        if e.detail == Gdk.NotifyType.INFERIOR: return False
        (self.cursor_in.add if on else self.cursor_in.discard)(win); self.desk.over = len(self.cursor_in); return False

    # ---- his drawing
    def cat_visible(self): return self.catwin.get_visible()
    def show_cat(self, on): self.cursor_in.discard(self.catwin); self.desk.over = len(self.cursor_in); self.catwin.show() if on else self.catwin.hide()
    def frame(self, i, flip, wide, gaze, eyes): self.now_shown = i, flip, wide, gaze, eyes; self.place()
    def mask(self, i, flip):      # the parts of a drawing you can click: runs of its pixels that aren't clear
        key = i, flip
        if key not in self.masks:
            w, h = self.cell; s = cairo.ImageSurface(cairo.FORMAT_ARGB32, w, h); c = cairo.Context(s)
            a = self.cat.built['across'] if self.cat else 16; c.set_source_surface(self.sheet, -(i % a) * w, -(i // a) * h); c.paint(); s.flush()
            data, line, alpha, out, P = bytes(s.get_data()), s.get_stride(), 3 if sys.byteorder == 'little' else 0, [], self.px
            for y in range(h):
                x = 0; row = data[y * line + alpha:y * line + alpha + 4 * w:4]
                while x < w:
                    if not row[x]: x += 1; continue
                    x0 = x
                    while x < w and row[x]: x += 1
                    out.append(cairo.RectangleInt((w - x if flip else x0) * P, y * P, (x - x0) * P, P))
            if len(self.masks) > 700: self.masks.clear()
            self.masks[key] = cairo.Region(out)
        return self.masks[key]
    cat = None
    def corner_of(self, seen):      # where his window goes and where the drawing sits in it: by the point that touches the ledge, so he can lean, climb and hang
        c, S, P = self.cat, self.scale, self.px; half = round(c.half * S)
        px, py, mx, my = round(c.x * S), round(c.y * S), round((c.x + c.lx) * S), round((c.y + c.ly) * S)
        left, top = half + px - mx + (c.pin[0] * P - self.cell[0] * P if self.now_shown[1] else -c.pin[0] * P), half + py - my - c.pin[1] * P
        e = seen.get_extents(); r = c.area()
        if e.width and not (c.act and c.act.to is not None):      # whatever he does and wears, all of him stays on the screen: a drawing that would cross its edge moves in. Not while he leaps to another screen, or where one touches this one
            x0, y0 = mx - half + left + e.x, my - half + top + e.y; x1, y1 = x0 + e.width, y0 + e.height - 2 * P      # 2: his paws may stand on the edge of the panel
            sx = round(max(0, r.left * S - x0) - max(0, x1 - r.right * S)); sy = round(max(0, r.top * S - y0) - max(0, y1 - r.bottom * S))
            if sx or sy:
                open_ = c.open_sides(r)
                if (-1 if sx > 0 else 1) not in open_: mx += sx
                if (-2 if sy > 0 else 2) not in open_: my += sy
        return mx - half, my - half, left, top
    def place(self):
        if not self.cat: return
        i, flip = self.now_shown[:2]; seen = self.mask(i, flip).copy()
        x, y, left, top = self.corner_of(seen); self.corner = left, top; seen.translate(left, top)
        self.catwin.touch(cairo.Region() if self.cat.through and not self.cat.drag else seen, seen); self.catwin.put(x, y); self.catwin.queue_draw(); self.place_cloud()
    def through(self, on): self.place()
    filming, corner = False, (0, 0)
    def hide_drawing(self): self.filming = True; self.catwin.queue_draw()
    def paint_cat(self, ctx):
        if self.filming: return      # the film shows him
        i, flip, wide, gaze, eyes = self.now_shown; w, h = self.cell; a = self.cat.built['across']; ctx.translate(*self.corner); ctx.scale(self.px, self.px); ctx.set_antialias(cairo.ANTIALIAS_NONE)
        if flip: ctx.translate(w, 0); ctx.scale(-1, 1)
        def cut(s, sx, sy, x, y, w, h): ctx.set_source_surface(s, x - sx, y - sy); ctx.get_source().set_filter(cairo.FILTER_NEAREST); ctx.rectangle(x, y, w, h); ctx.fill()
        cut(self.sheet, i % a * w, i // a * h, 0, 0, w, h)
        if wide and len(self.eyes) >= wide: cut(self.eyes[wide - 1], i % a * w, i // a * h, 0, 0, w, h)
        if gaze and eyes and self.gaze:
            for e in 0, 1: cut(self.gaze, ((gaze - 1) * 2 + e) * self.gaze_w, wide * self.gaze_h, eyes[e], eyes[2], self.gaze_w, self.gaze_h)
    def fit_all(self):      # everything that depends on how big he is
        c, P = self.cat, self.px; self.masks.clear()
        self.cloud_px, self.cloud_k = max(P, self.full_px), max(P, self.full_px) / self.base      # a small cat still has words you can read and buttons you can hit
        n = 2 * round(c.half * self.scale); self.catwin.fit(n, n)
        if self.fish_rows:
            k = self.fish_k = norton.whole(1.5 * P); w, h = max(44 * self.scale, len(self.fish_rows[0]) * k), max(44 * self.scale, len(self.fish_rows) * k)
            self.fishwin.fit(w, h); self.fishwin.touch(cairo.Region(cairo.RectangleInt(0, 0, int(w), int(h))), cairo.Region(cairo.RectangleInt(0, 0, int(w), int(h))))
        self.slingwin.fit(133 * P, 106 * P); n = int(max(44 * self.scale, 20 * P)); self.ballwin.fit(n, n); self.ballwin.touch(cairo.Region(cairo.RectangleInt(0, 0, n, n)))
        if self.cloud_ready: self.size_buttons(); self.cloud()

    # ---- costumes
    def keep_costume(self, id_): norton.keep('costume.txt', id_)
    def load_wear(self, id_):      # read on a second thread, so he never stutters
        job = self.load = Bag(id=id_, done=False)
        def read():
            try: info, film, sheet = read_wear(norton.DESIGN.read_text('utf-8'), id_); job.info, job.film, job.sheet = info, picture(film) if film else None, picture(sheet) if sheet else None
            except Exception as e: job.error = e
            job.done = True
        t = threading.Thread(target=read, daemon=True); t.start(); return t
    def wear_ready(self): return not self.load or self.load.done
    def open_wear(self, id_):      # the numbers of its film, once it has been read. None when it can't be
        job = self.load
        if job and job.id == id_ and not job.error and job.film and job.info.get('clip'): self.reel = job.film; return job.info['clip']
        self.load = None; self.no_costume(id_, job.error if job and job.error else 'it has no film'); return None
    def no_costume(self, id_, why): norton.log(f'costume {id_}: {why}'); self.notify(self.D['look']['name'], self.words_for['noCostume'])
    def put_on(self, id_):      # into it at once. What can't be read leaves him as he is
        job = self.load if self.load and self.load.id == id_ and self.load.done else None
        self.load = None
        try:
            if not job and id_ != 'none': self.load_wear(id_).join(); job, self.load = self.load, None
            if job and job.error and id_ != 'none': raise job.error
            if id_ == 'none': self.sheet, self.eyes, built = self.plain, self.plain_eyes, None
            else:
                if not job.sheet: raise ValueError('it has no drawings')
                for p in self.D['pose']:
                    if p != 'hero' and p not in job.info['at'] or not job.info['pin'].get(p): raise ValueError(f'it has no drawings for {p}')
                self.sheet, self.eyes, built = job.sheet, [], job.info
            b = built or self.D['built']; self.cell = b['w'], b['h']; self.masks.clear(); self.now_shown = (0, *self.now_shown[1:3], 0, None)
            self.cat.wears(id_, built); self.fit_all(); self.place()
        except Exception as e: self.no_costume(id_, e)
    def start_film(self, s):
        c, P = s.clip, self.px; wide = c['w'] * P; self.clip, self.film_flip, self.film_at = c, s.w < 0, 0
        self.filmwin.fit(wide, c['h'] * P); self.filmwin.put(round(s.x * self.scale) - (wide if s.w > 0 else 0), round(s.room.bottom * self.scale) - c['ground'] * P); self.filmwin.show(); self.filmwin.up()
    def film(self, f):
        if f != self.film_at: self.film_at = f; self.filmwin.queue_draw()
    def end_film(self): self.filmwin.hide(); self.reel, self.filming = None, False; self.catwin.queue_draw()
    def paint_film(self, ctx):
        if not self.reel: return
        c, f = self.clip, self.film_at; ctx.scale(self.px, self.px)
        if self.film_flip: ctx.translate(c['w'], 0); ctx.scale(-1, 1)
        ctx.set_source_surface(self.reel, -(f % c['across']) * c['w'], -(f // c['across']) * c['h']); ctx.get_source().set_filter(cairo.FILTER_NEAREST); ctx.rectangle(0, 0, c['w'], c['h']); ctx.fill()

    # ---- the fish, the slingshot and the ball
    def drag_with(self, win, take, move, drop):
        def down(_, e):
            if e.button == 1 and e.type == Gdk.EventType.BUTTON_PRESS: take()
            return True
        def moved(_, e):
            if e.state & Gdk.ModifierType.BUTTON1_MASK: move(e.x_root / self.scale, e.y_root / self.scale)
            return True
        win.connect('button-press-event', down); win.connect('motion-notify-event', moved); win.connect('button-release-event', lambda _, e: (drop() if e.button == 1 else None, True)[1]); win.connect('grab-broken-event', lambda *_: (drop(), False)[1])
    def show_win(self, win, on):
        if on: win.show()
        else: win.hide(); self.cursor_in.discard(win); self.desk.over = len(self.cursor_in)
    def show_fish(self, on): self.show_win(self.fishwin, on)
    def show_sling(self, on): self.show_win(self.slingwin, on)
    def show_ball(self, on): self.show_win(self.ballwin, on)
    def fish_box(self): return self.fishwin.box[0] / self.scale, self.fishwin.box[1] / self.scale
    def place_fish(self, x, y): w, h = self.fishwin.box; self.fishwin.put(round(x * self.scale - w / 2), round(y * self.scale - h))
    def bite(self, part, left): self.bitten, self.bite_left = int(part * len(self.fish_rows[0])), left; self.fishwin.queue_draw()
    def paint_fish(self, ctx):
        k, n, (w, h) = self.fish_k, len(self.fish_rows[0]), self.fishwin.box; ctx.translate((w - n * k) // 2, h - len(self.fish_rows) * k); ctx.scale(k, k)
        rows = [r[:n - self.bitten] + '.' * self.bitten if self.bite_left else '.' * self.bitten + r[self.bitten:] for r in self.fish_rows]
        pixels(ctx, rows, {'B': self.D['color']['border'], '#': self.D['color'].get('fish', '#6FB7E8'), 'w': self.D['color']['cloud']})
    def place_sling(self, x, floor, rise):
        self.slingwin.put(round((x - 66.5 * self.cat.size) * self.scale), round((floor - 106 * self.cat.size) * self.scale))
        if rise != self.rise: self.rise = rise; self.slingwin.queue_draw()
        if not self.slingwin.get_screen().is_composited(): self.slingwin.touch(cairo.Region(), cairo.Region(cairo.RectangleInt(54 * self.px, 60 * self.px, 25 * self.px, 46 * self.px)))
    def band(self, x, y):
        if (x, y) != self.band_at: self.band_at = x, y; self.slingwin.queue_draw()
    def paint_sling(self, ctx):
        ctx.scale(self.px, self.px); ctx.translate(0, self.rise); ctx.save(); ctx.translate(54, 60); pixels(ctx, self.D['toy']['sling'], self.ink); ctx.restore()
        x, y = self.band_at; dots = []
        for x0 in 57, 75:
            dx, dy = 66 + x - x0, 106 - y - 64; n = max(1, abs(dx), abs(dy)); dots += [(round(x0 + dx * i / n), round(64 + dy * i / n)) for i in range(n + 1)]
        for ink, by, w, h in ('B', 1, 3, 4), ('R', 0, 1, 2):
            ctx.set_source_rgb(*rgb(self.ink[ink]))
            for a, b in dots: ctx.rectangle(a - by, b - by, w, h)
            ctx.fill()
    def place_ball(self, x, y, turn):
        n = self.ballwin.box[0]; self.ballwin.put(round(x * self.scale - n / 2), round(y * self.scale - n / 2))
        if turn != self.spin: self.spin = turn; self.ballwin.queue_draw()
    def paint_ball(self, ctx):
        n = self.ballwin.box[0]; ctx.translate((n - 15 * self.px) // 2, (n - 15 * self.px) // 2); ctx.scale(self.px, self.px); rows = self.D['toy']['ball']
        for _ in range(int(self.spin) // 90 % 4): rows = [''.join(r) for r in zip(*rows[::-1])]
        pixels(ctx, rows, self.ink)

    # ---- the cloud over his head: a line, the app's words, and his buttons
    def build_cloud(self):
        css = Gtk.CssProvider(); css.load_from_data(b'.norton, .norton button { background: none; background-color: transparent; border: none; box-shadow: none; outline: none; padding: 0; margin: 0; min-width: 0; min-height: 0; }')
        Gtk.StyleContext.add_provider_for_screen(Gdk.Screen.get_default(), css, Gtk.STYLE_PROVIDER_PRIORITY_USER)
        self.cloudwin.get_style_context().add_class('norton'); self.told = None; self.buttons = {}
        self.cloud_px = max(self.px, self.full_px); self.cloud_k = self.cloud_px / self.base
        d, box = self.D, Gtk.Box(orientation=Gtk.Orientation.VERTICAL); self.line, self.words, self.row = Say(self), Say(self, d['size']['wordsWidth'], True), Gtk.Box(halign=Gtk.Align.CENTER)
        n = self.wide = max(9, round(d['size']['button'] / self.base)); self.rows = button_rows(n); c = d['color']
        kinds = dict(action=(c['action'], c['onAction']), danger=(c['danger'], c['text']), on=(c['on'], c['text']), off=(c['off'], c['cloud']), app=(self.app['color'], '#FFFFFF'))
        for id_, b in d['button'].items():
            w = Gtk.Button(relief=Gtk.ReliefStyle.NONE, can_focus=False); a = Gtk.DrawingArea(); w.add(a); w.label_text = self.fill(b['label']); w.get_accessible().set_name(w.label_text)
            icon = d['icon'].get(self.app['icon'] if b['icon'] == 'app' else b['icon']) or d['icon']['open']
            a.connect('draw', self.paint_button, w, icon, *kinds.get(b['kind'], (c['button'], c['text']))); w.area = a
            w.connect('clicked', self.pressed_button, id_); w.connect('state-flags-changed', lambda w, _: w.area.queue_draw())
            w.connect('enter-notify-event', self.point_at, w); w.connect('leave-notify-event', self.point_at, None); self.buttons[id_] = w; self.row.pack_start(w, False, False, 0); w.show_all(); w.set_no_show_all(True)
        self.words.set_no_show_all(True); box.pack_start(self.line, False, False, 0); box.pack_start(self.words, False, False, 0); box.pack_start(self.row, False, False, 0)
        self.stack = box; self.cloudwin.add(box); box.show_all(); self.cloud_ready = True; self.size_buttons()
        self.row.connect('size-allocate', lambda *_: GLib.idle_add(self.touch_cloud))
    def size_buttons(self):
        n = int(max(44 * self.cloud_k, (self.wide + 2) * self.cloud_px))
        for w in self.buttons.values(): w.area.set_size_request(n, n)
    def paint_button(self, a, ctx, w, icon, face, ink):      # his own pixels: a round button with its drawing. It lifts when you point at it and goes down when you press.
        P, f = self.cloud_px, w.get_state_flags(); by = P if f & Gtk.StateFlags.ACTIVE else -P if f & Gtk.StateFlags.PRELIGHT else 0
        W, H, q = a.get_allocated_width(), a.get_allocated_height(), norton.whole(self.D['size'].get('iconPixel', 2) * self.cloud_k)
        ctx.save(); ctx.translate((W - self.wide * P) // 2, (H - self.wide * P) // 2 + by); ctx.scale(P, P); pixels(ctx, self.rows, {'B': self.D['color']['border'], 'F': face}); ctx.restore()
        ctx.translate((W - len(icon[0]) * q) // 2, (H - len(icon) * q) // 2 + by); ctx.scale(q, q); pixels(ctx, icon, {'#': ink}); return False
    def point_at(self, _, e, w):      # no words on the buttons: point at one, and the line says what it does
        self.told = w; self.line.set(w.label_text) if w else self.cloud(); self.fit_cloud(); return False
    def cloud(self):
        if not self.cloud_ready: return
        c, st = self.cat, self.D['state']; s = st[c.state()]; n = self.news() if c.mood == 'idle' else None
        text = self.fill(s['line']).replace('{agent}', n.name if n else ''); show = [b for b in c.buttons() if not (b in ('mute', 'unmute') and not self.app['mute'])]
        for id_, w in self.buttons.items(): w.set_visible(id_ in show)
        if self.told and not self.told.get_visible(): self.told = None
        if not self.told: self.line.set(text)
        self.words.set(self.words.text); self.words.set_visible(bool(s.get('live') and c.open and self.words.text)); self.row.set_visible(bool(show))
        self.catwin.get_accessible().set_name(f"{self.D['look']['name']}. {text}. {'Hide' if c.open else 'Show'} his buttons")
        self.fit_cloud(); on = c.cloud_shown()
        if on and not self.cloud_on: self.cloudwin.show()
        elif not on and self.cloud_on: self.cloudwin.hide(); self.told = None; self.cursor_in.discard(self.cloudwin); self.desk.over = len(self.cursor_in)
        self.cloud_on = on
    def fit_cloud(self): _, n = self.stack.get_preferred_size(); self.cloudwin.fit(n.width, n.height); self.place_cloud(); GLib.idle_add(self.touch_cloud)
    def touch_cloud(self):      # only the buttons take clicks, not the clear space round them
        r = cairo.Region()
        for w in self.buttons.values():
            if w.get_visible() and self.row.get_visible(): a = w.get_allocation(); r.union(cairo.RectangleInt(a.x, a.y, a.width, a.height))
        self.cloudwin.touch(r, cairo.Region(cairo.RectangleInt(0, 0, *self.cloudwin.box))); return False
    def place_cloud(self):
        if not self.cloud_ready or not self.cat: return
        c, S = self.cat, self.scale; r = c.area(); w, h = self.cloudwin.box[0] / S, self.cloudwin.box[1] / S; x = c.x + c.lx
        up = c.built.get('up') or (0, 0)      # how much higher he is in this costume, standing and held
        top = c.y - ((17 + up[1]) * c.size if c.drag and c.has_held else c.tall + up[0] * c.size) - h - 6 * c.size; left = x - w / 2
        if top < r.top: left = x + c.body * 0.7 if x + c.body * 0.7 + w < r.right else x - c.body * 0.7 - w      # no room over his head: next to him
        self.cloud_at = max(r.left, min(r.right - w, left)), max(r.top, top); self.cloudwin.put(round(self.cloud_at[0] * S), round(self.cloud_at[1] * S))
    def cloud_hover(self):
        if not self.cloud_on: return False
        (x, y), (l, t), (w, h) = self.desk.mouse(), self.cloud_at, self.cloudwin.box; return l <= x < l + w / self.scale and t <= y < t + h / self.scale
    def pressed_button(self, _, id_):
        c = self.cat
        if id_ in ('talk', 'retry'): self.start_call('button pressed')
        elif id_ in ('mute', 'unmute'): self.link and self.link.say('mute')
        elif id_ == 'end': self.link and self.link.say('end')
        elif id_ == 'open': self.show_app()
        elif id_ == 'follow': c.set_follow(True)
        elif id_ == 'unfollow': c.set_follow(False)
        elif id_ == 'treat': c.new_treat()
        elif id_ == 'play': c.start_game()
        elif id_ == 'unplay': c.stop_game(); c.set_cloud(False)
        elif id_ == 'see':
            win = c.news.app if c.news else 0; c.set_cloud(False)
            if win: self.desk.show(win)
    def show_app(self):
        win = self.desk.window_of(self.app['match'])
        if win: self.desk.show(win)
        else: open_app(self.app)

    # ---- your hand on him
    def cat_down(self, _, e):
        if e.button == 3 and e.type == Gdk.EventType.BUTTON_PRESS: self.menu = self.make_menu(); self.menu.popup_at_pointer(e); return True
        if e.button != 1: return True
        if e.type == Gdk.EventType._2BUTTON_PRESS: self.twice = True; return True
        if e.type == Gdk.EventType.BUTTON_PRESS: self.cat.away = False; self.press, self.dragged, self.twice = (e.x_root, e.y_root), False, False
        return True
    def cat_move(self, _, e):
        if not self.press or not e.state & Gdk.ModifierType.BUTTON1_MASK: return True
        x, y = e.x_root / self.scale, e.y_root / self.scale
        if self.cat.drag: self.cat.carry(x, y)
        elif abs(e.x_root - self.press[0]) + abs(e.y_root - self.press[1]) >= 7 * self.scale and not self.cat.dressing: self.dragged = True; self.cat.pick_up(x, y)
        return True
    def cat_lost(self, *_):      # something else took the mouse
        self.press = None; self.cat.let_go(); return False
    def cat_up(self, _, e):
        if e.button != 1 or not self.press: return True
        self.press = None
        if self.dragged: self.cat.let_go()
        else: self.cat.tap(self.twice)
        return True

    # ---- his voice
    def read_volume(self):
        page = self.D['does'].get('volume') or 0; self.volume = page
        try:
            mine, was = map(float, norton.kept('volume.txt', '').split())
            if was == page: self.volume = max(0, min(100, mine))      # what you picked in his menu, until norton.html says something new
        except ValueError: pass
        self.sounds.load(self.volume)
    def set_volume(self, to): self.volume = to; self.sounds.load(to); norton.keep('volume.txt', f"{to} {self.D['does'].get('volume') or 0}"); to > 0 and self.cat.start_meow()
    def sound(self, kind): return self.sounds.play(kind) if self.sounds and self.volume > 0 else 0
    def hush(self): self.sounds and self.sounds.hush()

    # ---- news from other AI apps
    def news(self):      # the news he is telling, or, when you tap him, who waits for you and who is working
        if not self.cat: return None
        if self.cat.news: return self.cat.news
        busy = self.news_from.busy() if self.tells() else None
        return Bag(state=busy[0], name=busy[1]) if busy else None
    def tells(self): return self.D['does'].get('news') is not False and 'agentAsk' in self.D['state']
    def step_news(self):      # never during a call, never over a film, never while you hold him
        c, doing = self.cat, self.news_from.doing; new = self.news_from.read()
        if c.news and c.news.id in new and not doing[c.news.id]['tell']: c.set_cloud(False)      # you answered it
        front = None
        def watching(id_):      # its window is in front: you can see it yourself
            nonlocal front
            if front is None: front = self.desk.active()
            return id_ in agents.AGENTS and self.desk.is_of(front, agents.AGENTS[id_]['app'])
        if c.news and c.news.state == 'agentAsk' and watching(c.news.id): doing[c.news.id]['what'] = 'work'; c.set_cloud(False)      # you went to its window: you have seen it
        if c.mood != 'idle' or c.drag or c.dressing or not self.cat_visible() or (c.open and self.cloud_hover()): return
        for id_, a in doing.items():
            if not a['tell']: continue
            a['tell'] = False
            if (a['what'] == 'done' and time.time() - a['at'] > 90) or watching(id_): continue
            words = agents.AGENTS[id_]['app'] if id_ in agents.AGENTS else []
            if not c.test_busy():      # he waves a paw at you
                up = bool(c.side); c.stop_plan(8)
                if not c.calm: c.set_plan(*([step('let')] if up else []), step('pose', pose='play', s=1.6))
            c.news = Bag(id=id_, name=agents.name_of(id_), state='agentAsk' if a['what'] == 'ask' else 'agentDone', app=self.desk.window_of(words))
            c.set_cloud(True, 600 if a['what'] == 'ask' else self.D['motion']['closeAfter'] + 4); return

    # ---- calls
    def start_link(self):
        self.link_at, self.linked = time.monotonic(), False; self.link = norton.Helper([sys.executable, str(norton.HERE / 'calls.py'), self.D['does'].get('voice') if self.D['does'].get('voice') in VOICE else 'claude'], self.link_says, self.link_ended)
        if self.show_words: self.link.say('words on')
    def link_says(self, line):
        import json
        try: s = json.loads(line)
        except ValueError: return
        if 'error' in s: norton.log(f"call link: {s['error']}")
        if 'live' in s:
            self.linked = True
            if s['live'] and not self.live: self.said = None; self.said_id = ''
            self.live, self.muted, self.audio = s['live'], s['muted'], s['audio']; self.said = s.get('said') if self.live else None
        if 'result' in s: self.call_over(s['result'] == 'connected', s.get('why', ''))
    def link_ended(self, why):
        norton.log(f'call link stopped: {why}'); self.link, self.live, self.linked = None, False, True
        if self.starting: self.call_over(False, "Calls need AT-SPI. Install at-spi2-core and gir1.2-atspi-2.0 (Fedora, Arch: at-spi2-core), then log in again." if 'atspi' in why.lower().replace('-', '') else why[-200:])
    def start_call(self, how):
        if not self.cat.calls or self.starting or self.live: return
        norton.log(how); self.starting, self.call_by = True, time.monotonic() + 75; self.stop_ears(); self.cat.set_mood('starting')
        if not self.link: self.start_link()
        self.link.say('call')
    def call_over(self, ok, why):
        if not self.starting: return
        self.starting = False; norton.log(f"call: {'connected' if ok else 'failed'} {why}")
        if not ok: self.cat.set_mood('failed'); why and self.notify(self.fill(self.D['state']['failed']['line']), why)
    def split(self, text):      # pieces short enough to read over his head, cut after a sentence where that works
        out, p = [], ''
        for w in text.split(' '):
            if p and (len(p) + len(w) > 100 or (len(p) >= 40 and p[-1] in '.?!\u0964')): out.append(p); p = ''
            p = f'{p} {w}'.strip()
        return out + [p] if p else out
    def set_words(self, text):
        if text != self.words.text: self.words.text = text; self.cloud()
    def step_said(self, now):      # Claude's sentences, piece by piece, about as fast as they are said. The last piece stays until he has been quiet for a while.
        if not (self.live and self.show_words and self.said): self.set_words(''); return
        id_, text = self.said
        if id_ != self.said_id: self.said_id, self.said_at = id_, now
        if self.cat.talking: self.quiet_at = now + 8
        at, all_, n = (now - self.said_at) * 14, self.split(text), 0
        if not all_: return
        while n < len(all_) - 1 and at >= len(all_[n]): at -= len(all_[n]); n += 1
        self.set_words('' if n == len(all_) - 1 and at > len(all_[n]) + 112 and now > self.quiet_at else all_[n])

    # ---- the wake phrase
    def start_ears(self):
        d = norton.VOICE_DIR; self.hearing = False
        self.ears = norton.Helper([str(d / 'bin/python'), str(norton.HERE / 'ears.py'), str(d / 'model'), str(self.D['does']['sensitivity']), ','.join(self.phrases)], self.ears_say, self.ears_ended)
    def stop_ears(self):
        if self.ears: self.ears.stop(); self.ears = None
        self.hearing = False
    def ears_say(self, line):
        if line == 'ready': self.hearing = True; self.deaf_for = 0; norton.log('listening')
        elif line.startswith('wake '):
            sure = float(line[5:])
            if time.monotonic() < self.sounds.meowing and sure < 0.8: return      # one of his meows sounds a bit like it
            if self.on: self.start_call(f'heard the phrase ({sure:.2f})')
    def ears_ended(self, why):
        self.ears, self.hearing = None, False; self.deaf_for += 1; self.retry_at = time.monotonic() + min(300, 5 * 2 ** min(self.deaf_for, 6))
        if self.deaf_for < 4: norton.log(f'not listening: {why}')

    # ---- his menu: right-click him, or his head in the panel
    def make_menu(self):
        m, W, c = Gtk.Menu(), self.words_for, self.cat; idle = c.mood == 'idle'
        def add(text, do=None, on=None, to=m, enabled=True):
            i = Gtk.CheckMenuItem(label=text, active=on) if on is not None else Gtk.MenuItem(label=text); i.set_sensitive(enabled)
            if do: i.connect('activate', lambda *_: self.safely(do))
            to.append(i); return i
        def line(to=m): to.append(Gtk.SeparatorMenuItem())
        def sub(text, enabled=True): s = Gtk.Menu(); add(text, enabled=enabled).set_submenu(s); return s
        if self.live:
            add(W['end'], lambda: self.link and self.link.say('end'))
            if self.app['mute']: add(W['unmute'] if self.muted else W['mute'], lambda: self.link and self.link.say('mute'))
            if self.audio: add(W['audio'], lambda: (self.show_app(), self.link and self.link.say('audio')))
        elif c.calls: add(W['talk'], lambda: self.start_call('menu used'), enabled=not self.starting)
        if self.live or c.calls: line()
        if idle and not c.calm: add(W['zoomies'], c.start_zoomies); add(W['climb'], c.go_climbing)
        if idle and c.has_treat: add(W['treat'], c.new_treat)
        if idle and c.has_game: add(W['play'], lambda: c.stop_game() if c.game and not c.game.over else c.start_game(), bool(c.game and not c.game.over))
        if self.costumes:
            s = sub(W['costume'], idle and self.cat_visible()); worn = c.dressing or c.wear
            for id_, name in [('none', W['plain']), *self.costumes.items()]: add(name, lambda id_=id_: c.start_costume(id_), id_ == worn, s)
            line(s); add(W['more'], lambda: norton.open_file(norton.ROOT / 'costumes/index.html'), to=s)
        if not c.calm and not self.desk.blind: add(W['follow'], lambda: c.set_follow(not c.follow), c.follow)
        add(W['walk'] if c.still else W['stay'], lambda: c.set_still(not c.still)); add(W['show'] if c.hidden else W['hide'], self.hide)
        s = sub(W['volume'])
        for v in 0, 5, 10, 15, 20, 30, 50, 100: add(f'{v}%' if v else W['silent'], lambda v=v: self.set_volume(v), v == self.volume, s)
        s = sub(W['size']); full = self.full_px; low, high = max(1, math.ceil(full * 0.5)), full * 3; by = math.ceil((high - low + 1) / 8)
        for n in range(low, high + 1):
            if (n - full) % by == 0: add(f'{round(100 * n / full)}%', lambda n=n: self.set_size(n), n == self.px, s)
        add(W['edit'], lambda: norton.open_file(norton.DESIGN)); line()
        calls = self.live or c.calls; add(W['calls'], self.toggle_calls, c.calls, enabled=not (self.live or self.starting))
        if calls and self.can_hear: add(W['deafen'] if self.on else W['listen'], self.toggle_ears)
        if calls and self.app.get('spoken'): add(W['words'], self.toggle_words, self.show_words)
        s = sub(W['agents']); ids = [i for i in agents.AGENTS if agents.found(i)]
        for id_ in ids: on = agents.connected(id_); add(agents.name_of(id_), lambda id_=id_, on=on: self.connect_agent(id_, not on), on, s)
        if not ids: add(W['none'], to=s, enabled=False)
        add(W['boot'], self.toggle_boot, norton.BOOT.exists()); add(W['quit'], Gtk.main_quit)
        m.show_all(); return m
    def safely(self, do):
        try: do()
        except Exception as e: norton.log(f'error: {type(e).__name__}: {e}')
    def hide(self): self.cat.hidden = not self.cat.hidden; self.cat.show_cat()
    def come_out(self):
        if self.cat.hidden: self.hide()
        return True
    def set_size(self, px):
        if px == self.px or self.cat.drag: return
        self.px = px; self.masks.clear(); self.cat.resize(px / self.scale); self.fit_all(); self.place(); norton.keep('size.txt', round(100 * px / self.full_px))
        if self.cat.treat: self.cat.move_fish(self.cat.treat.x, self.cat.treat.y)
    def toggle_calls(self):      # off: no microphone, no call buttons, and he doesn't look at the app. News from AI apps has its own switch
        if self.live or self.starting: return
        on = self.cat.calls = not self.cat.calls; norton.keep('calls.txt', 'on' if on else 'off'); self.retry_at = 0; self.cat.set_cloud(False)
        if on: self.link or self.start_link()
        else:
            self.stop_ears()
            if self.link: self.link.stop(); self.link = None
    def toggle_ears(self): self.on = not self.on; self.retry_at = 0; self.on or self.stop_ears()
    def toggle_words(self): self.show_words = not self.show_words; self.link and self.link.say('words on' if self.show_words else 'words off')
    def connect_agent(self, id_, on):
        a = agents.AGENTS[id_]
        try: agents.set_agent(id_, on); self.notify(f"{a['name']} is {'connected' if on else 'disconnected'}", a['note'] if on else 'His lines are out of its settings again.')
        except (ValueError, OSError) as e: norton.log(f'{id_}: {e}'); self.notify(f"{a['name']} is not connected", str(e))
    def toggle_boot(self):
        if norton.BOOT.exists(): norton.BOOT.unlink(); return
        path = ''.join('\\' * 4 if ch == '\\' else '\\' * 2 + ch if ch in '"`$' else '%%' if ch == '%' else ch for ch in str(norton.ROOT / 'start.sh'))      # the rules of .desktop files: escaped twice
        agents.save(norton.BOOT, f'[Desktop Entry]\nType=Application\nName=Norton\nComment=The cat on your screen\nExec=sh "{path}" --boot\nX-GNOME-Autostart-Delay=5\n')
    def notify(self, title, text):
        try: subprocess.Popen(['notify-send', '-a', 'Norton', '--', title, text], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        except OSError: norton.log(f'{title}: {text}')

    # ---- his head in the panel, where the desktop has a place for it
    def head(self, kind):      # listening: his head. live: with a red dot. off: grey, with a line through. Never colour alone.
        f = norton.DATA / f'icon-{kind}.png'; s = cairo.ImageSurface(cairo.FORMAT_ARGB32, 64, 64); c = cairo.Context(s); x, y, n = self.D['built']['head']
        c.save(); c.scale(64 / n, 64 / n); c.set_source_surface(self.plain, -x, -y); c.get_source().set_filter(cairo.FILTER_NEAREST); c.rectangle(0, 0, n, n); c.fill(); c.restore()
        if kind == 'off':
            c.set_operator(cairo.OPERATOR_HSL_SATURATION); c.set_source_rgb(0.5, 0.5, 0.5); c.mask_surface(self.copy(s), 0, 0); c.set_operator(cairo.OPERATOR_OVER)
            for w, ink in (14, '#FFFFFF'), (7, '#C0392B'): c.set_line_width(w); c.set_source_rgb(*rgb(ink)); c.move_to(8, 56); c.line_to(56, 8); c.stroke()
        if kind == 'live':
            for r, ink in (17, '#FFFFFF'), (12, '#C0392B'): c.set_source_rgb(*rgb(ink)); c.arc(47, 47, r, 0, 2 * math.pi); c.fill()
        s.write_to_png(str(f)); return str(f)
    @staticmethod
    def copy(s): t = cairo.ImageSurface(cairo.FORMAT_ARGB32, s.get_width(), s.get_height()); c = cairo.Context(t); c.set_source_surface(s); c.paint(); return t
    def make_tray(self):
        I = norton.indicator()
        if not I: return
        self.icons = {k: self.head(k) for k in ('listening', 'live', 'off')}
        self.tray = I.Indicator.new('norton-cat', self.icons['listening'], I.IndicatorCategory.APPLICATION_STATUS); self.tray.set_status(I.IndicatorStatus.ACTIVE); self.tray.set_title('Norton')
    def update_look(self):
        c = self.cat; name = self.app['name']; c.phrase = self.hearing or self.starting or self.live or not self.can_hear
        c.set_mood('starting' if self.starting else ('muted' if self.muted else 'live') if self.live else 'failed' if c.mood == 'failed' else 'idle')
        text = f'{name} call is live{", microphone off" if self.muted else ""}' if self.live else 'Norton: here, voice calls are off' if not c.calls else 'Norton: here. Tap him to call' if not self.can_hear else 'Norton: not listening' if not self.on else 'Norton: listening for the phrase' if self.hearing else 'Norton: here, not listening yet'
        if text != self.state_was: self.state_was = text; norton.keep('state.txt', f'{os.getpid()}\n{text}\n')
        if self.tray:      # its menu is made ahead of time, so it is made again when something in it changed
            look = (text, c.calls, c.mood, c.still, c.hidden, c.follow, c.wear, c.dressing, self.volume, self.px, self.show_words, self.audio, bool(c.game and not c.game.over), self.cat_visible(), norton.BOOT.exists(), tuple(agents.connected(i) for i in agents.AGENTS) if time.monotonic() > getattr(self, 'agents_at', 0) else self.tray_look[-1] if self.tray_look else ())
            if time.monotonic() > getattr(self, 'agents_at', 0): self.agents_at = time.monotonic() + 5
            if look != self.tray_look: self.tray_look = look; self.tray_menu = self.make_menu(); self.tray.set_menu(self.tray_menu); self.tray.set_icon_full(self.icons['live' if self.live else 'listening' if self.hearing or not self.can_hear or not c.calls else 'off'], text)

    # ---- the two clocks: one for him, as fast as he moves, and a slow one for everything else
    def beat(self):
        try: self.desk.look(); self.cat.tick()
        except Exception as e:
            import traceback
            norton.log(f"cat error: {type(e).__name__}: {e} at {traceback.extract_tb(e.__traceback__)[-1].name} line {traceback.extract_tb(e.__traceback__)[-1].lineno}"); self.cat.beat = 100
            if os.environ.get('NORTON_STRICT'): traceback.print_exc(); os._exit(3)
        GLib.timeout_add(max(8, int(self.cat.beat)), self.beat); return False
    def tick(self):
        self.safely(self.slow); return True
    def slow(self):
        now = time.monotonic(); c = self.cat
        if self.starting and now > self.call_by: self.call_over(False, f"{self.app['name']} did not answer")
        want = c.calls and self.on and self.can_hear and not self.live and not self.starting      # during a call the microphone is let go
        if self.ears and not want: self.stop_ears(); self.retry_at = now + 1
        elif want and not self.ears and now >= self.retry_at: self.start_ears()
        (self.meter.on.set if self.live else self.meter.on.clear)()
        self.update_look(); c.set_voice(self.meter.level if self.live else 0); self.step_said(now)
        if now > self.news_at:
            self.news_at = now + 0.5
            if self.tells(): self.step_news()
            if not (self.menu and self.menu.get_visible()):      # some window managers put a new window over him
                for w in self.slingwin, self.ballwin, self.fishwin, self.catwin, self.cloudwin, self.filmwin: w.up()
        if now > self.file_at:      # norton.html was saved: come back with the new design. Never in the middle of a call, never with a broken file
            self.file_at = now + 2; t = self.file_time()
            if t and t != self.time and c.mood == 'idle':
                self.time = t
                try: read_design(norton.DESIGN.read_text('utf-8')); self.again = True; Gtk.main_quit()
                except (ValueError, OSError) as e: norton.log(f'norton.html was saved with a mistake, keeping the old design: {e}')
    def run(self):
        for s in signal.SIGTERM, signal.SIGINT, signal.SIGHUP: GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, s, Gtk.main_quit)
        GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGUSR1, self.come_out)
        self.make_tray(); self.cat.calls and self.start_link(); self.cat.show_cat(); self.place(); self.beat(); GLib.timeout_add(100, self.tick); self.slow(); norton.log('started')
        try: Gtk.main()
        finally:
            self.stop_ears(); self.hush(); self.link and self.link.stop(); self.meter.on.clear()
            if not self.again: norton.STATE.unlink(missing_ok=True)
            self.sounds.dir.cleanup(); norton.log('stopped')
        return self.again
