# Okay Claude, with Norton

Say **"Okay Claude"** or **"Hey Claude"** and a Claude voice call starts in the desktop app. **Norton**, an orange and white pixel cat,
lives on the screen and carries the call. Windows only.

This is an unofficial personal project. It is not made by, or connected to, Anthropic.

## What you need

- Windows 10 or 11, with the Claude desktop app in English, signed in, and its voice mode available.
- An English speech recogniser in Windows, for the wake phrase (Settings > Time & language > Speech). Without it, tapping Norton still starts a call.
- A microphone on this PC. If you control the PC remotely, your voice has to reach *its* microphone, or neither Norton nor Claude hears you.

## Get it

Clone this repo, or download the ZIP and unpack it, then double-click `start.cmd`. Nothing is installed. Windows may warn about scripts that were downloaded:
read `okay-claude.ps1` first if you want to know what it does, then decide.

## Use it

- **On / off:** double-click `start.cmd` / `stop.cmd`.
- **Start with Windows:** press Win+R, type `shell:startup`, and put a shortcut to `start.cmd` in that folder. Delete the shortcut to stop it.
- **Tap him** and his cloud opens with Talk to Claude. **Drag him** to put him somewhere else.
- **On a call** the cloud opens by itself with Mute, Open Claude and End call. Tap him to fold it to a small "Live" tag. His mouth moves when Claude talks.
- **Icon by the clock:** his head = listening for the phrase; with a red dot = a call is live; grey with a line = not listening. Right-click it for the
  menu: talk, zoomies, go climbing, stay put, hide, change Norton, stop listening, Claude's words, quit.

## What he does by himself

Walks, washes, naps (then stretches), jumps onto windows that aren't maximised, climbs the sides of windows and of the screen, sometimes
walks upside down along the top of the screen and drops back onto his feet, bats at your cursor, plays at the corners of a window (disturb him there and he
sometimes falls off), licks the minimise and close buttons (clicks go through him), gets zoomies. Move or resize his window and he puffs up and hangs on;
minimise, close or maximise it and he jumps and runs. On the edges of the screen clicks go through him, and he lets go when your cursor
comes to him there. He holds still when the cursor is on him, sits during a call, and hides for full-screen films and games.
Every habit has its own switch.

## Change him: norton.html

`norton.html` is his whole design system in one file: colours, build, light, coat, face, movements, habits and timings, the cloud, every word he says.
Open it in Chrome or Edge, change anything in the panel, press **Save to the app** and choose this same file the first time. A running Norton
comes back with the change in about 5 seconds (not during a call). A file with a mistake is ignored and he keeps his last good look.

He is a small 3D model (egg shapes, one lamp) drawn as pixels by the page. Saving draws every frame into one picture inside the file (`built`), and the app
plays that picture. So the drawing code is only in the page, and the moving-around code is only in the app.

## Private by design

- The phrase is recognised on this PC by Windows' own offline recogniser. This script saves no audio and sends nothing.
- His mouth follows one number, how loud the Claude app is, from Windows' volume mixer. No sound is captured. It is read only during a call.
- With Claude's words on, it reads the text in Windows' Live Captions window during a call and shows it. It is not saved.
- `%TEMP%\okay-claude.log` holds times, scores (near misses too) and results, never words.
- It lets go of the microphone while a call is on. The call itself is Claude's own voice call, like one started by hand.
- A false match would start a real call: Norton and his cloud show it, and End call stops it.

## If it misses you, or wakes by itself

In `norton.html`, What he does: change the phrases, or "How sure he must be" (lower if it misses you, higher if it wakes by itself).

## How it works

`okay-claude.ps1` (Windows PowerShell, nothing installed) runs everything; `desk.cs` knows the window edges and the loudness (compiled when it starts).
It finds the Claude app's own buttons through Windows accessibility by their English names ("Talk to Claude", "End call", ...) and presses them.
**If a Claude update renames them, or the app is in another language, change the names at the top of `$Link`.** With no session open it uses
`claude://code/continue?session=last`. With Windows' "Animation effects" off, he sits still.

## Check it

    powershell -NoProfile -ExecutionPolicy Bypass -File okay-claude.ps1 -Test     # the phrases in each installed voice, no microphone
    powershell -NoProfile -STA -ExecutionPolicy Bypass -File okay-claude.ps1 -Demo # every state on screen, starts no call
    powershell -NoProfile -STA -ExecutionPolicy Bypass -File okay-claude.ps1 -Snapshot <folder>   # the same, saved as pictures

Checked 2026-12-30: 48 behaviours with pretend windows (dragging him off a wall or the ceiling too) and 10 on a real one (clicks reach the button he licks, he backs down its side and climbs up again); every state in pictures, with and without Windows' animations; the phrases in both voices; saving, reloading and
a broken file; the page's dials, undo, painter, phone width and still mode. He moves with the screen's
refresh: usually a step every 17 ms, now and then one around 40 (before: 31, and around 50). The load is the same as the version before it, side by side:
18% of one processor core with an invisible Norton kept moving almost all the time, less when he rests. Known: a party hat loses a few pixels at the top while he pulls himself over an edge.

Not checked yet: his mouth while Claude talks in a real call (it works with a test voice), hiding on full screen, Claude's words, a second screen (he stays on the main one),
and a start right after a PC restart.

## Credits

DialKit (the page's panel) is by Josh Puckett, MIT licence, inside `norton.html`.
