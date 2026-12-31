"""A pretend Claude for test-screen.sh: a window with the call buttons Norton looks for, by name. Not part of Norton."""
import gi
gi.require_version('Gtk', '3.0')
from gi.repository import GLib, Gtk      # noqa: E402

GLib.set_prgname('claude-desktop')
win, box = Gtk.Window(title='Claude'), Gtk.Box()
def show(*names):      # noqa: E302
    for c in box.get_children(): box.remove(c)
    for n in names: b = Gtk.Button(label=n); b.connect('clicked', pressed, n); box.add(b)
    box.show_all()
def pressed(_, n):      # noqa: E302
    if n == 'Talk to Claude': show('End call', 'Turn off microphone')
    elif n == 'End call': show('Talk to Claude')
    else: show('End call', 'Turn on microphone' if n == 'Turn off microphone' else 'Turn off microphone')
show('Talk to Claude'); win.add(box); win.connect('destroy', Gtk.main_quit); win.show_all(); Gtk.main()      # noqa: E702
