"""Where the windows, the screens and the mouse are, on X11 (and, as far as it lets us, under Wayland through XWayland).
The Linux twin of ../desk.cs. Everything goes in and out in design pixels: screen pixels divided by the display scale."""
import time

from cat import Perch, Room

FULL, HIDDEN, MAX_H, MAX_V = '_NET_WM_STATE_FULLSCREEN', '_NET_WM_STATE_HIDDEN', '_NET_WM_STATE_MAXIMIZED_HORZ', '_NET_WM_STATE_MAXIMIZED_VERT'
AWAY = (-1e6, -1e6)


def seen_edges(r, front, rooms, least, under, above):
    """The stretches of the top edge of window r (left, top, right, bottom) that can be seen. front: the windows before it.
    rooms: screens from left to right. under: how far below the top of a screen he needs. above: how far over its panel."""
    open_ = []
    for q in rooms:      # the parts of the edge that are on a screen, joined where two screens touch
        if not q.top + under <= r[1] <= q.bottom - above: continue
        a, b = max(q.all[0], r[0]), min(q.all[2], r[2])
        if b <= a: continue
        if open_ and a - open_[-1][1] < 2: open_[-1][1] = max(b, open_[-1][1])
        else: open_.append([a, b])
    for f in front:
        if f[1] > r[1] or f[3] < r[1]: continue
        cut = []
        for a, b in open_:
            if f[2] <= a or f[0] >= b: cut.append([a, b]); continue
            if f[0] > a: cut.append([a, f[0]])
            if f[2] < b: cut.append([f[2], b])
        open_ = cut
    return [s for s in open_ if s[1] - s[0] >= least]


class Desk:
    def __init__(self, scale, monitors, wayland=False):
        """monitors: a function that gives (id, is the main one, whole, without panels) for each screen, in screen pixels."""
        from Xlib import X, Xatom, display, error
        self.X, self.Xatom, self.errors = X, Xatom, (error.XError, error.ConnectionClosedError)
        self.d = display.Display(); self.root = self.d.screen().root
        self.scale, self.monitors = scale, monitors
        self.blind = wayland      # under Wayland the mouse can only be seen over his own windows
        self.over = 0; self.at_mouse, self.mask = AWAY, 0
        self.kept, self.shot, self.shot_at, self.tops = {}, [], -1.0, {}
        self.idle_from = self.find_idle(wayland)

    def prop(self, w, name, kind=None):
        p = w.get_full_property(self.d.intern_atom(name), kind if kind is not None else self.X.AnyPropertyType)
        return list(p.value) if p and not isinstance(p.value, (bytes, str)) else p.value if p else []
    def names(self, atoms): return {self.d.get_atom_name(a) for a in atoms}
    def fixed(self, w):      # what hardly ever changes about a window, kept for two seconds
        k = self.kept.get(w.id)
        if k and time.monotonic() - k['at'] < 2: return k
        gtk, frame = self.prop(w, '_GTK_FRAME_EXTENTS'), self.prop(w, '_NET_FRAME_EXTENTS')      # left, right, top, bottom
        # the first is an invisible shadow that is part of the window, the second a frame that is not
        by = [-n for n in gtk] if len(gtk) == 4 else frame if len(frame) == 4 else [0, 0, 0, 0]
        kinds = self.names(self.prop(w, '_NET_WM_WINDOW_TYPE'))
        k = self.kept[w.id] = dict(at=time.monotonic(), by=by, skip=bool(kinds & {'_NET_WM_WINDOW_TYPE_DOCK', '_NET_WM_WINDOW_TYPE_DESKTOP', '_NET_WM_WINDOW_TYPE_NOTIFICATION', '_NET_WM_WINDOW_TYPE_SPLASH'}))
        return k
    def rect(self, w):      # as you see it, frame included and shadow left out
        g, by = w.get_geometry(), self.fixed(w)['by']
        p = self.root.translate_coords(w, 0, 0); s = self.scale
        return (p.x - by[0]) / s, (p.y - by[2]) / s, (p.x + g.width + by[1]) / s, (p.y + g.height + by[3]) / s
    def status(self, w):
        if w.get_attributes().map_state != self.X.IsViewable: return {HIDDEN}
        return self.names(self.prop(w, '_NET_WM_STATE'))
    def windows(self):      # front to back: (id, rect, states). At most four times a second.
        now = time.monotonic()
        if now - self.shot_at < 0.25: return self.shot
        out = []
        try:
            ids = self.prop(self.root, '_NET_CLIENT_LIST_STACKING') or self.prop(self.root, '_NET_CLIENT_LIST')
            here = (self.prop(self.root, '_NET_CURRENT_DESKTOP') or [None])[0]
        except self.errors: ids, here = [], None
        for id_ in reversed(ids):
            w = self.d.create_resource_object('window', id_)
            try:
                if self.fixed(w)['skip']: continue
                on = (self.prop(w, '_NET_WM_DESKTOP') or [None])[0]
                if on is not None and here is not None and on not in (here, 0xFFFFFFFF): continue      # on another workspace
                state = self.status(w)
                if HIDDEN in state: continue
                r = self.rect(w)
                if r[2] - r[0] >= 40 and r[3] - r[1] >= 40: out.append((id_, r, state))
            except self.errors: continue      # it closed just now
        for id_ in set(self.kept) - set(ids): del self.kept[id_]
        self.shot, self.shot_at = out, time.monotonic()
        return out

    def rooms(self, look):
        s, out, wins = self.scale, [], self.windows() if look else []
        front = self.active() if look else 0
        for id_, main, a, w in self.monitors():
            a, w = tuple(n / s for n in a), tuple(n / s for n in w)
            mid = (a[0] + a[2]) / 2, (a[1] + a[3]) / 2
            top = next((x for x in wins if x[1][0] <= mid[0] < x[1][2] and x[1][1] <= mid[1] < x[1][3]), None)      # the one you see in the middle of that screen
            full = any(x and (FULL in x[2] or not {MAX_H, MAX_V} & x[2]) and all(abs(p - q) < 1 for p, q in zip(x[1], a)) for x in [top, *(x for x in wins if x[0] == front)])
            out.append(Room(id=id_, main=main, full=full, left=w[0], top=w[1], right=w[2], bottom=w[3], all=a))
        return out
    def perches(self, under, above, every):
        rooms = sorted((r for r in self.rooms(False) if every or r.main), key=lambda r: r.all[0])
        out, front = [], []
        for id_, r, state in self.windows():
            if not {MAX_H, MAX_V} <= state and FULL not in state: out += [Perch(window=id_, left=a, right=b, top=r[1]) for a, b in seen_edges(r, front, rooms, 220, under, above)]
            front.append(r)
        return out
    def top_of(self, id_):      # where a window is now: left, top, right, bottom. None when it is closed, minimised, maximised or on another workspace
        now, w = time.monotonic(), self.d.create_resource_object('window', id_)
        try:
            k = self.tops.get(id_)
            if not k or now - k[0] > 0.15:
                state, on, here = self.status(w), self.prop(w, '_NET_WM_DESKTOP'), self.prop(self.root, '_NET_CURRENT_DESKTOP')
                gone = HIDDEN in state or {MAX_H, MAX_V} <= state or FULL in state or bool(on and here and on[0] not in (here[0], 0xFFFFFFFF))
                self.tops = {id_: (now, gone), **{i: t for i, t in self.tops.items() if i != id_ and now - t[0] < 1}}; k = self.tops[id_]
            return None if k[1] else self.rect(w)
        except self.errors: return None
    def at(self, x, y): return next((id_ for id_, r, _ in self.windows() if r[0] <= x < r[2] and r[1] <= y < r[3]), 0)      # the window you see at this point

    def look(self):      # once for every moment of his: where the mouse is, and whether a button is down
        try: p = self.root.query_pointer()
        except self.errors: return
        self.at_mouse, self.mask = (p.root_x / self.scale, p.root_y / self.scale), p.mask
    def mouse(self): return AWAY if self.blind and not self.over else self.at_mouse
    def pressed(self): return bool(self.mask & (self.X.Button1Mask | self.X.Button2Mask | self.X.Button3Mask))

    def find_idle(self, wayland):
        """A function that gives the seconds since your last key or mouse move, or None when this desktop doesn't say. Not which key."""
        def gnome():
            from gi.repository import Gio
            bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
            return bus.call_sync('org.gnome.Mutter.IdleMonitor', '/org/gnome/Mutter/IdleMonitor/Core', 'org.gnome.Mutter.IdleMonitor', 'GetIdletime', None, None, Gio.DBusCallFlags.NO_AUTO_START, 300, None).unpack()[0] / 1000
        def x11():
            from Xlib.ext import screensaver
            return screensaver.query_info(self.root).idle / 1000
        for ask in [gnome] if wayland else [x11, gnome]:
            try: ask(); return ask
            except Exception: pass
    def idle(self):
        if not self.idle_from: return None
        try: return self.idle_from()
        except Exception: self.idle_from = None; return None

    # ---- the windows of other AI apps
    def active(self):
        try: return (self.prop(self.root, '_NET_ACTIVE_WINDOW') or [0])[0]
        except self.errors: return 0
    def is_of(self, id_, words):
        if not id_ or not words: return False
        try: kind = self.d.create_resource_object('window', id_).get_wm_class() or ()
        except self.errors: return False
        from calls import is_app
        return any(is_app(k, words) for k in kind)
    def window_of(self, words):
        try: ids = self.prop(self.root, '_NET_CLIENT_LIST')
        except self.errors: ids = []
        return next((i for i in ids if self.is_of(i, words)), 0) if words else 0
    def show(self, id_):      # to the front, back from the panel if it was minimised
        from Xlib.protocol import event
        w = self.d.create_resource_object('window', id_)
        e = event.ClientMessage(window=w, client_type=self.d.intern_atom('_NET_ACTIVE_WINDOW'), data=(32, [2, self.X.CurrentTime, 0, 0, 0]))      # 2: you asked for it
        self.root.send_event(e, event_mask=self.X.SubstructureRedirectMask | self.X.SubstructureNotifyMask); self.d.flush()
