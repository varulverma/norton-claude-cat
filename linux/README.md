# Norton for Linux

> **Not tested on a real Linux computer yet.** I don't have a Linux system at the moment, so I wrote this version without being able to try it.
> An automatic test starts him on Ubuntu with a pretend screen, and that passes. Nobody has seen him on a real Linux desktop so far, so expect rough edges.
> If you try him, please [tell me how it went](https://github.com/varulverma/norton-claude-cat/issues), also when it simply works. [What to send](#tell-me-how-it-went) is below.

He is the same cat as on Windows, with the same `norton.html`, sounds and costumes. Only the program around him is new.

## Get him running

**1. Install what he needs.** Most desktops have most of it already.

Debian, Ubuntu, Linux Mint, Pop!_OS:

```sh
sudo apt install python3-gi python3-gi-cairo gir1.2-gtk-3.0 python3-xlib at-spi2-core gir1.2-atspi-2.0 pulseaudio-utils libnotify-bin
```

Fedora:

```sh
sudo dnf install python3-gobject python3-cairo gtk3 python3-xlib at-spi2-core pulseaudio-utils libnotify
```

Arch, Manjaro:

```sh
sudo pacman -S python-gobject python-cairo gtk3 python-xlib at-spi2-core libpulse libnotify
```

**2. Get his folder.** Press the green **Code** button on GitHub, choose **Download ZIP** and unpack it, or clone the repo. Keep all of it together.

**3. Start him,** in that folder:

```sh
sh start.sh
```

He sits at the bottom right of your main screen. The first time, his page opens in your browser too. `sh stop.sh` ends him.

Something missing? This says what:

```sh
python3 linux/norton.py --check
```

**Right-click him** for his menu: volume (his sounds start off), size, costumes, other AI apps, *Start when I log in*, Quit. With `gir1.2-ayatanaappindicator3-0.1` installed (and, on GNOME, the AppIndicator extension) his head is in the panel too, with the same menu. Did you hide him and there is no icon? Run `sh start.sh` again and he comes out.

## X11 or Wayland

He needs X11 to know where your windows and your cursor are. Wayland keeps that from every program, on purpose. `echo $XDG_SESSION_TYPE` tells you which one you have. Some login screens let you pick an "X11" or "Xorg" session.

| | X11 | Wayland |
|---|---|---|
| Walks, climbs the sides of the screen, naps, treats, ball, costumes, sounds | yes | yes |
| Being picked up, tapped and petted | yes | yes |
| News from AI apps, calls | yes | yes, but *Show me* can't always bring the app to the front |
| Climbs your windows | yes | only the few that still use X11 |
| Follows, chases and pounces on your cursor | yes | no |
| Hides for full-screen films | yes | only for X11 apps |

This table is how he is made. The Wayland column has not been tried.

## Calls

He starts a call in the [Claude desktop app](https://code.claude.com/docs/en/desktop-linux), which is in beta on Linux, for Debian and Ubuntu. Tap him and press the orange button.

- **Quit Claude completely before the first call.** He finds the app's buttons the way a screen reader does, and Claude shows them only when it is started for that. He starts it that way himself.
- The app has to be in English and signed in, with voice mode available to you.
- Anthropic's Linux page doesn't mention voice calls. People do use them there, and [one of them couldn't hear Claude's voice](https://github.com/anthropics/claude-code/issues/117687). So this is the part I'm least sure of.
- Don't want calls? Switch off *Voice calls with Claude* in his menu.

## "Okay Claude" (optional)

Linux has no speech recogniser of its own, so this adds [Vosk](https://alphacephei.com/vosk/), which works offline. It downloads the Vosk package from PyPI and an English model of about 40 MB from its makers.

```sh
sh linux/setup-voice.sh
```

On Debian, Ubuntu and Mint it also needs `python3-venv`. Restart him afterwards. `sh linux/setup-voice.sh --remove` takes it out again.

He mishears you, or wakes by himself? Change *How sure he must be* in `norton.html`. The number was chosen for Windows' recogniser, so a different one may suit Vosk better. If you find a good one, tell me.

## Different from Windows

- The microphone button doesn't fill with green when you speak.
- Codex and Antigravity: he can press their call buttons, but he doesn't show their words. Windows uses its Live Captions for that.
- When he licks a window's buttons he guesses where they are, because every desktop draws them differently.

## Privacy

- He stores his settings, his log and one word for each AI app in `~/.local/share/norton-cat`. The log holds times, scores and results, never what was said.
- With "Okay Claude" installed, the microphone goes to Vosk on your own computer and nowhere else. He lets go of it during a call.
- During a call he measures how loud Claude is, for his mouth. For that he reads the sound Claude plays, turns each piece into one number and forgets it.
- He opens no internet connection. Only `setup-voice.sh` does, when you run it.

## Remove him

Untick your AI apps and *Start when I log in* in his menu, quit, then delete his folder and `~/.local/share/norton-cat`.

## Tell me how it went

Open an [issue](https://github.com/varulverma/norton-claude-cat/issues) with:

1. your system and desktop, for example "Ubuntu 24.04, GNOME, Wayland";
2. what `python3 linux/norton.py --check` prints;
3. what you did and what happened, with a picture if you can;
4. the last lines of `~/.local/share/norton-cat/norton.log`.

Good things to try first: does he show up without a box around him? Can you click things right beside him? Does he climb onto a window, and ride along when you move it? Does the menu open? Does a second screen work? Do sounds play?

**Looks too big or too small?** Pick another *Size*, or set the display scale yourself: `NORTON_SCALE=2 sh start.sh`.

## The files

| File | What it is |
|---|---|
| `norton.py` | Start, stop, sounds, and the helpers beside him |
| `cat.py` | What he does. Knows nothing about Linux |
| `ui.py` | His windows, buttons and menu (GTK 3) |
| `desk.py` | Where the windows, screens and cursor are (X11) |
| `calls.py` | Finds and presses the voice app's buttons (AT-SPI) |
| `ears.py`, `setup-voice.sh` | "Okay Claude" (Vosk) |
| `agents.py` | Connects other AI apps, and disconnects them |
| `test_cat.py` | Checks that need no screen: `python3 linux/test_cat.py` |
| `test-screen.sh`, `pretend_claude.py` | Starts him on a pretend screen and plays with him |

## What has been checked

By automatic tests, since 31 December 2026. They run again on GitHub whenever this version changes.

- **On Ubuntu 22.04 and 24.04, X11, with a pretend screen:** he starts, sits there without a box around him, opens his buttons when tapped, can be picked up and dropped, shows his menu and stops.
- **Calls, with a pretend Claude app:** he finds the buttons, starts the call, mutes and hangs up.
- **"Okay Claude", with a computer voice:** Vosk hears "okay claude" and "hey claude", and doesn't fall for "okay google".
- **His behaviour, on pretend windows and screens:** 17 groups of checks, among them hours of him on his own with windows, screens, taps and calls coming and going at random. Connecting and disconnecting all seven AI apps in a pretend home folder.

**Not tried yet by anyone:** a real Linux desktop (GNOME, KDE, Cinnamon, Xfce), Wayland, the real Claude app and a real call, a real microphone and voice, hearing his sounds, the icon in the panel, a second screen and high display scales, and Fedora or Arch.
