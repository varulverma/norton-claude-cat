# Norton, the cat who carries your AI calls

<p align="center"><img src="docs/norton-climbing.gif" width="650" alt="Norton walks across a garden, climbs the wall, walks upside down along the ceiling, drops and lands on his feet"></p>

Norton is an orange and white pixel cat who lives on your Windows screen. He walks along the taskbar, climbs your windows and sometimes
strolls across the ceiling. Say **"Okay Claude"** and he starts a voice call in the Claude desktop app, then sits with you while you talk.
He also tells you when Claude, Codex, Antigravity or another AI app needs your answer or has finished a job. Got a second screen? He uses that too.

He is free, nothing gets installed, and every part of him can be changed: his coat, his face, his habits, his words.

> This is an unofficial personal project. It is not made by, or connected to, Anthropic, OpenAI, Google or any other company named here.

**The guide**

1. [How he fits with Claude](#how-he-fits-with-claude)
2. [Get him running](#get-him-running)
3. [What you see, with or without Claude](#what-you-see-with-or-without-claude)
4. [Start a call](#start-a-call)
5. [His cloud, during a call](#his-cloud-during-a-call)
6. [Codex, Antigravity and other AI apps](#codex-antigravity-and-other-ai-apps)
7. [The icon and menu by the clock](#the-icon-and-menu-by-the-clock)
8. [Everything he does](#everything-he-does)
9. [More than one screen](#more-than-one-screen)
10. [Make him yours](#make-him-yours)
11. [Things to try first](#things-to-try-first)
12. [Privacy](#privacy)
13. [When something isn't right](#when-something-isnt-right)
14. [How it works](#how-it-works)
15. [What has been checked, and what hasn't](#what-has-been-checked-and-what-hasnt)
16. [Licence and credits](#licence-and-credits)

---

## How he fits with Claude

Claude's desktop app already has voice calls. Norton is the way in, and the face on top.

| | Who does it |
|---|---|
| Hears "Okay Claude" | Norton, on your PC, with Windows' own offline recogniser |
| Starts, mutes and ends the call | Norton presses the Claude app's own buttons for you |
| Listens to you, thinks and answers | Claude, in its own app, with your own account |
| Shows what is going on | Norton: his cloud says who is talking, and his mouth moves when Claude speaks |

So the call is an ordinary Claude voice call, the same as one you start by hand. Norton has no AI of his own, needs no API key and doesn't change your plan or its limits.
When no call is on he is simply a cat.

## Get him running

**You need**

- Windows 10 or 11.
- For calls: the [Claude desktop app](https://claude.ai/download), in English, signed in, with voice mode available. Without it he is still a cat, and still watches your other AI apps.
- An English speech recogniser in Windows, for the wake phrase: Settings > Time & language > Speech. Without it you can still start a call by tapping him.
- A microphone on this PC. If you control the PC from somewhere else, your voice has to reach *its* microphone.

**Then**

1. Press the green **Code** button on this page, choose **Download ZIP**, and unpack it. Or clone the repo.
2. Double-click **`start.cmd`**. After a few seconds Norton is on your taskbar.
3. The very first time, his page opens in your browser. It begins with **Start here**, a walkthrough of eight short steps: what he is for, how to call, where to find him, how to switch him off.
4. To stop him, double-click **`stop.cmd`**, or choose Quit in his menu.

<p align="center"><img src="docs/start.png" width="560" alt="The walkthrough, step 2 of 8, Switch him on: Norton stretches in his garden, with his head beside the clock on a small taskbar, and two short paragraphs below"></p>

You can open the page again whenever you like: *Change Norton* in his menu, or double-click `norton.html`.

Windows may warn you about scripts that came from the internet. That is a good habit: `okay-claude.ps1`, `agents.ps1` and `desk.cs` are all the code that runs, and you can read them first.

**Start him with Windows:** right-click his head by the clock and tick *Start with Windows*. Untick it to undo it.

**Remove him:** untick your AI apps and *Start with Windows* in his menu, quit, and delete his folder. Two small leftovers are the folder `%LOCALAPPDATA%\NortonCat` and the files that start with `okay-claude` in `%TEMP%`.

## What you see, with or without Claude

Norton is his own small program. **Claude doesn't have to be open, and he doesn't start it** until you ask for a call. When he runs there is no window and nothing in the taskbar's row of apps, only:

- **the cat**, at the bottom right of your main screen when he starts;
- **his head by the clock**, which is his menu. Windows may keep it behind the small arrow.

A black window shows for a few seconds while he starts and closes by itself. In Task Manager he is one *Windows PowerShell* process.

You can also start him from PowerShell, in his folder:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File okay-claude.ps1 -Start
```

`-Status` in place of `-Start` says what he is doing, and `-Stop` ends him.

## Start a call

Any of these:

- Say **"Okay Claude"** or **"Hey Claude"**.
- **Tap Norton**, then press **Talk to Claude** in his cloud.
- **Left-click his icon** by the clock.
- **Right-click the icon** and choose Talk to Claude.

He opens a session in the Claude app if none is open. If the call can't start within about 30 seconds he tells you and offers **Try again**.

<p><img src="docs/call-tapped.png" width="480" alt="Norton under a white pixel cloud. It says: Hi, I'm Norton. Say Okay Claude any time, or press the button. The button is Talk to Claude"></p>

## His cloud, during a call

The cloud over his head always says what is happening, in words.

| | He says | What it means |
|---|---|---|
| <img src="docs/call-starting.png" width="230" alt="Cloud: Starting your call"> | **Starting your call** | He is opening it in the Claude app. |
| <img src="docs/call-listening.png" width="300" alt="Cloud: Claude is listening, with Mute, Open Claude and End call"> | **Claude is listening** | Talk. |
| <img src="docs/call-talking.png" width="300" alt="Cloud: Claude is talking, with the words of the answer"> | **Claude is talking** | His mouth moves with the loudness of Claude's voice. |
| <img src="docs/call-muted.png" width="300" alt="Cloud: Claude is talking, your mic is off, with Unmute"> | **Your microphone is off** | You are muted. If Claude is still talking he says that too. |
| <img src="docs/call-folded.png" width="150" alt="Small cloud: Live, muted"> | **Live** | The cloud is folded. The call is still on. |
| <img src="docs/call-failed.png" width="240" alt="Cloud: Couldn't start the call, with Try again"> | **Couldn't start the call** | Press Try again, or start it in Claude itself. |

- **Mute / Unmute** turns your microphone off and on in the call.
- **Open Claude** brings the Claude window to the front.
- **End call** hangs up.
- **Tap Norton** to fold the cloud down to a small "Live" tag. Tap again to open it.

During a call he sits still beside the cloud. He is always visible then, even if you had hidden him, so a call is never on without a sign of it.

**Claude's words in the cloud:** choose *Show Claude's words* in his menu. This uses Windows Live Captions, so Windows opens its own caption window too.

## Codex, Antigravity and other AI apps

You give an AI app a long job and go on with something else. Norton tells you when to come back.

<p><img src="docs/agent-asks.png" width="330" alt="Norton under his cloud. It says: Codex needs you. It is waiting for your answer. The button is Show me"></p>

| He says | When |
|---|---|
| **Codex needs you** | It waits for your answer or your permission. He waves a paw and the cloud stays until you tap him or go to the app. |
| **Codex is done** | It finished a job of 20 seconds or more. A quick answer is not news. The cloud folds by itself. |
| **Working: Codex** | You tap him while it is busy. |

**Show me** brings the app's window to the front. He says nothing during a call, over a full-screen film, or when you are already looking at that app.

**Connect an app:** right-click his head, open *Tell me about other AI apps* and tick it. Only apps found on your PC are listed. Then restart that app once.

| App | Starts | Needs you | Done | Good to know |
|---|:-:|:-:|:-:|---|
| **Claude Code**, also inside the Claude desktop app | yes | yes | yes | |
| **Codex**, in the ChatGPT desktop app and the CLI | yes | yes | yes | Codex asks you to trust the new hooks once. Type `/hooks` in Codex. |
| **Antigravity**, app, CLI and IDE | yes | questions only | yes | It has no signal for a permission prompt. |
| **Cursor** | yes | no | yes | It has no signal for waiting. |
| **Gemini CLI** | yes | yes | yes | |
| **GitHub Copilot CLI** | yes | yes | yes | |
| **OpenCode** 1 | yes | yes | yes | |

**What a tick does:** these apps can run a small command of yours at certain moments, called hooks. A tick adds that command to the app's own settings file, next to anything you already have there, and keeps
a copy of the old file ending in `.before-norton`. Unticking takes it out again. The command writes one word (*work*, *ask* or *done*) to a file on your PC. It never reads what you typed or what the app answered.

**Any other agent** that can run a command works too. Tick one app first, which creates the command, then let your agent run it with its own name:

```powershell
& "$env:LOCALAPPDATA\NortonCat\agent.cmd" my-agent done
```

**Voice calls with another app:** on his page, *What he does* > *Calls go to*, choose Codex or Antigravity instead of Claude. His words and the wake phrase follow, so it becomes "Okay Codex".
This part is **new and has not been tried on a real call**: the button names come from those makers' help pages. If a call doesn't start, the names are in one list, `$VoiceApps` in `okay-claude.ps1`.

## The icon and menu by the clock

<img src="docs/icons.png" width="156" alt="Three icons: Norton's head, his head with a red dot, his head in grey with a line through it">

From left to right: **listening** for the phrase, **a call is live**, **not listening**. Windows may tuck the icon behind the small arrow; drag it out to keep it in view.

Right-click it for the menu:

| Menu | What it does |
|---|---|
| **Talk to Claude** / **End call** | Starts or ends the call. |
| **Mute** / **Unmute**, **Audio settings** | Only during a call. |
| **Zoomies!** | He races around, right now. |
| **Go climbing!** | He goes up the wall that is further from your cursor and all the way over the ceiling. If he is on a window, he climbs down its side. |
| **Stay put** / **Walk around** | Keeps him where he is, or lets him go. |
| **Hide Norton** / **Show Norton** | He still listens while hidden. |
| **Change Norton (design system)** | Opens his page, see [Make him yours](#make-him-yours). |
| **Stop listening for the phrase** / **Listen for the phrase** | Lets go of the microphone, or takes it back. |
| **Show Claude's words** | Claude's side of the call, written in the cloud. |
| **Tell me about other AI apps** | The AI apps on this PC. Tick the ones he should watch. |
| **Start with Windows** | Ticked: he is there every time you sign in. |
| **Quit Okay Claude** | Stops everything. |

Stay put, hidden and not listening last until you quit. After a restart he is back to normal.

## Everything he does

**You can always**

- **Tap him** to open or fold his cloud.
- **Drag him** anywhere. Let go and he drops to the window or taskbar below.
- **Reach for him.** He holds still when the cursor is on him, so he is easy to tap.

**He does the rest by himself.** Nearly every habit has its own switch on his page, under *What he does*.

| | Habit | What happens |
|---|---|---|
| <img src="docs/norton-walk.gif" width="96" alt="Norton walking"> | **Walks** | Along the taskbar or the top of a window. His feet follow the ground, so they never slide. |
| <img src="docs/norton-jump.gif" width="96" alt="Norton jumping"> | **Jumps onto windows** | He crouches, leaps in an arc and lands softly. Not on maximised windows. |
| <img src="docs/norton-climb.gif" width="96" alt="Norton climbing"> | **Climbs walls** | Up the sides of the screen and of your windows, then over the edge or back down. |
| <img src="docs/norton-ceil.gif" width="96" alt="Norton walking upside down"> | **Walks the ceiling** | Sometimes he goes on, upside down, along the top of the screen. Then he lets go and lands on his feet. |
| <img src="docs/norton-play.gif" width="96" alt="Norton batting with a paw"> | **Chases the cursor** | Move it near him and he runs after it and bats at it. After about 10 seconds he leaves it alone for a while. |
| <img src="docs/norton-lick.gif" width="96" alt="Norton licking"> | **Licks window buttons** | He leans over and licks minimise or close. Your click goes straight through him to the button. |
| <img src="docs/norton-play.gif" width="96" alt="Norton batting with a paw"> | **Plays with corners** | At the end of a window he bats at the corner. |
| <img src="docs/norton-fall.gif" width="96" alt="Norton falling with wide eyes"> | **Slips off** | Disturb him at a corner and sometimes he falls. He lands and shakes it off. |
| <img src="docs/norton-scare.gif" width="96" alt="Norton puffed up with wide eyes"> | **Gets scared** | Move or resize his window and he puffs up and hangs on. Minimise, close or maximise it and he jumps and runs. |
| <img src="docs/norton-run.gif" width="96" alt="Norton running"> | **Zoomies** | About every 15 minutes he races back and forth and over your windows, then he needs a nap. |
| <img src="docs/norton-nap.gif" width="96" alt="Norton asleep"> | **Naps** | For a minute or two. A call wakes him. |
| <img src="docs/norton-stretch.gif" width="96" alt="Norton stretching"> | **Stretches** | After every nap. |
| <img src="docs/norton-wash.gif" width="96" alt="Norton washing his face"> | **Washes his face** | When he has nothing better to do. |
| <img src="docs/norton-sit.gif" width="96" alt="Norton sitting"> | **Sits and blinks** | His tail sways and an ear flicks now and then. |

**He keeps out of your way**

- He hides when a film, a game or a presentation fills the screen.
- On the walls and ceiling of the screen, clicks go through him, and he lets go when your cursor comes near.
- If Windows' *Animation effects* are off, he sits still and does none of this.

## More than one screen

Plug in another screen and he notices within a second or so. He runs over, looks both ways, walks to the far end, climbs its wall, tries a window, and then has zoomies over all your screens. After a nap he is his normal self, on every screen.

- He walks from one screen to the next where they touch. If one sits higher, he hops the step.
- He climbs walls only where your screens end, not in between.
- A film fills one screen? He moves to another one.
- Unplug the screen he is on and he drops onto one that is left.
- In Windows the screens have to be set to **Extend** (<kbd>Win</kbd> + <kbd>P</kbd>). *Duplicate* counts as one screen.

Two switches in **What he does** turn this off: *Uses every screen* and *Explores a new screen*.

## Make him yours

<p align="center"><img src="docs/garden.png" alt="The page: Start here, with Norton in a pixel garden under a soft blue sky, a list of sections on the left and a panel of settings in the same pixel style on the right"></p>

`norton.html` is his garden, and his whole design system in one file. It works offline.

1. Choose **Change Norton** in his menu, or open `norton.html` in **Chrome or Edge**.
2. Change anything in the panel on the right. You see it on him at once.
3. Press **Save to the app**. The first time, choose this same `norton.html`.
4. If he is running, he comes back with his new look in about 5 seconds. During a call he waits until it is over.

Nothing is changed until you save. **Undo** (or <kbd>Ctrl</kbd> + <kbd>Z</kbd>) takes back one step at a time.

**Start from a coat**

<img src="docs/coats.png" width="592" alt="Seven cats: orange and white, ginger, tuxedo, grey tabby, calico, Siamese and snow">

Orange and white, Ginger all over, Tuxedo, Grey tabby, Calico, Siamese and Snow. Or press **Surprise me**.

**Then add extras**

<img src="docs/extras.png" width="678" alt="Party hat, crown, flower, glasses, bandana, bow tie, folded ears and round ears">

**What you can change, panel by panel**

| Panel | What is in it |
|---|---|
| **My cat** | His name. Coat: fur, stripes, white, how much white, and the pattern (stripes, plain, patches, points). Face: eye shape (big, bright, dots, small, happy), eye, iris, nose and ear colours, and ear shape (pointed, round, folded). Collar (band, bandana, bow) and charm (bell, tag). Wearing (party hat, crown, flower, glasses). Build: head, cheeks, ears, chubbiness, legs, tail. Size on the screen, and his outline. |
| **What he does** | Which app your calls go to. The wake phrases, and how sure he must be. Whether the cloud opens by itself and shows the app's words. Whether he tells you about other AI apps, and after how long a job. A switch for every habit. Every timing: walking, running and climbing speed, how long he sits and naps, how far he sees the cursor, how often he slips, how often he gets zoomies. |
| **Foundations** | The colours, letters and spacing of his cloud. |
| **Atoms** | The lamp that lights him, his shine and shadows, the live dot, the icon size. |
| **Molecules** | The buttons: size, labels, colours, icons. **His face is painted here too:** click an eye, his nose or his mouth and paint it pixel by pixel. |
| **Organisms** | The shape of the cloud, how he sits, and where the parts of his face go. |
| **Templates** | Every movement: how long it takes and how many drawings it has. |
| **Pages** | Every word he says and every line in his menu. `{name}` becomes his name, `{app}` the app you call and `{agent}` the AI app he talks about. |

<p align="center"><img src="docs/painter.png" width="720" alt="The painter: his nose as large squares, a list of paints beside it, and four small Nortons that change as you paint"></p>

The page looks after you a little. **Check** lists what could go wrong, such as text that is hard to read or a wake phrase that is too short. A real mistake stops the save,
and if the file ever does break, he ignores it and keeps his last good look.
**Plain letters** turns the page into Windows' normal font, and **Pause motion** makes everything still.

## Things to try first

| You want | Do this |
|---|---|
| Your own cat | Pick the closest coat, then change *Fur*, *White* and *Eye shape* in **My cat**. |
| Another name | *Name* in **My cat**. His cloud and menu follow. |
| A bigger or smaller cat | *Screen px for each of his pixels* in **My cat**. |
| Another wake phrase | *Phrases, with commas* in **What he does**. Use two or more words and try them, some work better than others. |
| A calm cat | Switch off *Zoomies*, *Chases the cursor* and *Licks window buttons* in **What he does**. |
| A cat who stays down | Switch off *Climbs walls*, *Walks the ceiling* and *Jumps onto windows*. |
| A wild cat | Set *Zoomies about every* to 3 minutes. |
| A cloud in the dark | Change *Cloud*, *Text* and *Border* in **Foundations**. The page tells you if the text is readable. |

<p align="center"><img src="docs/evening.png" width="600" alt="Norton in the evening garden, with stars and a moon. His cloud says: Claude is talking"></p>

## Privacy

- "Okay Claude" is recognised on this PC, offline. This project saves no audio and sends nothing.
- He lets go of the microphone while a call is on. What you say in a call goes to Claude, through Claude's own app.
- His mouth follows one number, how loud the Claude app is, from Windows' volume mixer. No sound is recorded. He reads it only during a call.
- With Claude's words on, he reads the text in the Live Captions window during a call and shows it. It is not saved.
- From your other AI apps he gets one word each time: working, needs you or done. Only from the ones you ticked, and never what was written.
- A small log, `%TEMP%\okay-claude.log`, holds times, scores and results. Never words.
- If he ever mishears, a real call starts. You will see it: he sits up, the cloud opens and his icon gets a red dot. **End call** stops it.

## When something isn't right

| What you see | What to do |
|---|---|
| He doesn't hear "Okay Claude" | Is the icon grey? Choose *Listen for the phrase*. Check the microphone in Windows' sound settings. Then lower *How sure he must be* in **What he does**. |
| He wakes when nobody called | Raise *How sure he must be*, or change the phrase. |
| "Couldn't start the call" | Open the Claude app, check that you are signed in and that voice mode works there, then Try again. |
| It worked before a Claude update | Claude may have renamed its buttons. The names he looks for are in `$VoiceApps` in `okay-claude.ps1`. The same goes for Claude in another language. |
| He says nothing about an AI app | Is it ticked in *Tell me about other AI apps*? Restart that app. In Codex, type `/hooks` and trust them. Jobs under 20 seconds are not announced. |
| He stays on one screen | Press <kbd>Win</kbd> + <kbd>P</kbd> and choose *Extend*. |
| He is gone | Look at the icon by the clock: *Show Norton*. He also hides for full-screen apps. |
| He never moves | Choose *Walk around* in the menu. Also check Settings > Accessibility > Visual effects > Animation effects. |
| The movement looks choppy | Over a remote connection every animation does. On the PC itself he moves with each refresh of the screen. |
| Save does nothing | Use Chrome or Edge. Other browsers can't write files: there the page copies the data for you to paste in. |

## How it works

| File | What it is |
|---|---|
| `norton.html` | His design system: values, drawings, words, his letters, and the page that edits them. The only file you need to change. |
| `okay-claude.ps1` | The app, in Windows PowerShell: hears the phrase, moves the cat, draws the cloud, presses Claude's buttons. |
| `agents.ps1` | Connects other AI apps, and disconnects them. Run it by itself to see which are connected. |
| `desk.cs` | Knows where the screens and window edges are and how loud Claude is. Compiled when he starts. |
| `start.cmd`, `stop.cmd` | On and off. |
| `docs/` | The pictures in this guide. |
| `LICENSE` | What you may do with all this. |
| `vrl.json` | The design rules this project follows. |

Norton is a small 3D model, a set of egg shapes under one lamp, drawn as pixels. When you save, the page draws every frame of every movement into one picture inside
the file, and the app plays that picture. That is why he has real light and shadow, and still costs little to run.

The Claude app is worked through Windows' accessibility names, the same way a screen reader would. With no session open he uses the link `claude://code/continue?session=last`.

**Check it yourself**

```powershell
# the wake phrases, spoken by each voice on this PC; uses no microphone
powershell -NoProfile -ExecutionPolicy Bypass -File okay-claude.ps1 -Test
```

```powershell
# every state on the screen; starts no call
powershell -NoProfile -STA -ExecutionPolicy Bypass -File okay-claude.ps1 -Demo
```

```powershell
# every state, saved as pictures in a folder of your choice
powershell -NoProfile -STA -ExecutionPolicy Bypass -File okay-claude.ps1 -Snapshot C:\norton-pictures
```

## What has been checked, and what hasn't

Checked on 30 December 2026, on one Windows 11 PC:

- his behaviour on pretend windows (39 checks) and on a real one (10), such as clicks reaching the button he licks;
- several screens, as **pretend screens** (50 checks): side by side, higher, lower, three in a row, plugged in and pulled out at awkward moments;
- his news about AI apps (22 checks), and connecting and disconnecting all seven on a pretend user folder: nothing that was there got lost;
- the real OpenCode and the real Claude Code telling him about a turn (for Claude Code the turn ended in a sign-in error, so "needs you" was not seen for real);
- 54 spoken phrases in two voices: the right ones wake him, similar ones like "Okay Google" and "Okay, cloudy" don't;
- every state of the cloud, in pictures;
- the page: the walkthrough with a keyboard, saving, undo, the panels, phone width, with motion off, and no faults from an automatic accessibility check.

He usually takes a step every 17 ms. An earlier version, kept moving almost all the time, used about 18% of one processor core; he uses less when he rests.

**Not checked yet:** a real second screen, and screens with different display scales. Codex, Antigravity, Cursor, Gemini CLI and Copilot CLI for real: their hooks follow the makers' documentation.
Voice calls with Codex or Antigravity. His mouth while Claude talks in a real call (it works with a test voice), hiding for full screen, Claude's words, and a start right after a PC restart.

**Known limits:** he was only checked at 100% display scale; at 125% his letters may look uneven. The app he calls has to be in English. Two sessions of the same AI app count as one. A party hat loses a few pixels while he pulls himself over an edge.

## Licence and credits

**The code is free to use, the cat is not.** The full text is in [LICENSE](LICENSE).

| | |
|---|---|
| **The code** | MIT licence. Use it, change it and share it, also in your own projects. Keep the notice. |
| **Norton himself**: his drawings, and his letters (*Norton Pixel*) | © 2026 Varul Verma, all rights reserved. Run him and change him for yourself as much as you like. Ask first before you share him or use him in something else. |

Building your own desktop pet on this code? Go ahead, and draw your own animal.

- Norton, his garden and his letters (*Norton Pixel*) were drawn for this project.
- The settings panel is [DialKit](https://github.com/joshpuckett/dialkit) by Josh Puckett, MIT licence. The notice is inside `norton.html`.
- Claude is a product of Anthropic. Codex, ChatGPT, Antigravity, Gemini, Cursor, Copilot and OpenCode belong to their makers. This project is not affiliated with or endorsed by any of them.
