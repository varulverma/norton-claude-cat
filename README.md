# Norton, your own Claude pet

<p align="center"><img src="docs/norton-climbing.gif" width="650" alt="Norton walks across a garden, climbs the wall, walks upside down along the ceiling, drops and lands on his feet"></p>

Norton is a pet that lives with you and Claude, on your Windows screen. He walks along the taskbar, climbs your windows and sometimes strolls across the ceiling.
Say **"Okay Claude"** and he starts a voice call in the Claude desktop app, then sits with you while you talk.
Also, he tells you when Claude, Codex, Antigravity or another AI app needs your answer or has finished a job. Got a second screen? He uses that too.

<img src="docs/i-windows.svg" width="16" alt=""> Windows 10 and 11 &nbsp; <img src="docs/i-claude.svg" width="16" alt=""> Claude voice calls &nbsp; <img src="docs/i-github.svg" width="16" alt=""> Open source

He is free and nothing gets installed. Every part of him can be changed: his coat, his face, his habits, his words. The code is open source, so you can make your own cat with it.

| | What he does |
|:-:|---|
| <img src="docs/i-call.svg" width="22" alt=""> | **Picks up your calls.** Say "Okay Claude" or tap him, and the call starts in the Claude app. |
| <img src="docs/i-mic.svg" width="22" alt=""> | **Tells you what is on.** Listening, talking or mic off, in words and with a light on his headphones. |
| <img src="docs/i-claude.svg" width="22" alt=""> | **Shows Claude's words** over his head, a piece at a time. |
| <img src="docs/i-open.svg" width="22" alt=""> | **Watches your other AI apps** and waves a paw when one needs you. |
| <img src="docs/i-fish.svg" width="22" alt=""> | **Eats, purrs and meows,** with real cat sounds that start off. |
| <img src="docs/i-paw.svg" width="22" alt=""> | **Follows your cursor,** plays with it, and opens his eyes wide when it moves fast. |
| <img src="docs/i-screens.svg" width="22" alt=""> | **Uses every screen** you plug in. |
| <img src="docs/i-brush.svg" width="22" alt=""> | **Can be your cat.** One page changes his coat, his eyes and every word he says. |
| <img src="docs/i-lock.svg" width="22" alt=""> | **Stays on your PC.** The phrase is heard offline and no audio is saved. |

> This is an unofficial personal project. It is not made by, or connected to, Anthropic, OpenAI, Google or any other company named here.

**The guide**

1. [Why Norton exists](#why-norton-exists)
2. [How he fits with Claude](#how-he-fits-with-claude)
3. [Get him running](#get-him-running)
4. [What you see, with or without Claude](#what-you-see-with-or-without-claude)
5. [Start a call](#start-a-call)
6. [During a call](#during-a-call)
7. [Codex, Antigravity and other AI apps](#codex-antigravity-and-other-ai-apps)
8. [The icon and menu by the clock](#the-icon-and-menu-by-the-clock)
9. [Everything he does](#everything-he-does)
10. [More than one screen](#more-than-one-screen)
11. [Make him yours](#make-him-yours)
12. [Things to try first](#things-to-try-first)
13. [Privacy](#privacy)
14. [When something isn't right](#when-something-isnt-right)
15. [How it works](#how-it-works)
16. [What has been checked, and what hasn't](#what-has-been-checked-and-what-hasnt)
17. [Licence and credits](#licence-and-credits)

---

## Why Norton exists

Norton is my cat. A real one, white with light orange, and dark yellow eyes.

Claude's colours are orange and white too. So each time I open Claude, it feels like I'm talking to Norton, and I really wanted to see him there.
So I made that. Now he sits on my screen, and when I say "Okay Claude", he is the one who picks up.

He is my cat, but this doesn't have to stay about mine. The code is open source. Change the coat, the eyes and the name, and the cat on your screen is yours. I love cats, so I stayed with cats.

## How he fits with Claude

Claude's desktop app already has voice calls. Norton is the way in, and the face on top.

| | Who does it |
|---|---|
| Hears "Okay Claude" | Norton, on your PC, with Windows' own offline recogniser |
| Starts, mutes and ends the call | Norton presses the Claude app's own buttons for you |
| Listens to you, thinks and answers | Claude, in its own app, with your own account |
| Shows what is going on | Norton: he says who is talking, shows what Claude says, and his mouth moves when Claude speaks |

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
3. The very first time, his page opens in your browser. It begins with **Start here**, a walkthrough of nine short steps: what he is for, how to turn his sound on, how to call, where to find him, how to switch him off.
4. To stop him, double-click **`stop.cmd`**, or choose Quit in his menu.

<p align="center"><img src="docs/start.png" width="560" alt="The walkthrough, step 2 of 9, Switch him on: Norton stretches in his garden, with his head beside the clock on a small taskbar, and two short paragraphs below"></p>

You can open the page again whenever you like: *Change Norton* in his menu, or double-click `norton.html`.

Windows may warn you about scripts that came from the internet. That is a good habit: `okay-claude.ps1`, `agents.ps1` and `desk.cs` are all the code that runs, and you can read them first.

**Turn his sound on:** Norton has real cat sounds, and they are **off** until you want them. Right-click him, open *Volume* and pick a number. 15% is a quiet cat. Step 3 of the walkthrough lets you hear him first. More in [Everything he does](#everything-he-does), under *You can hear him*.

<p align="center"><img src="docs/sound.png" width="560" alt="The walkthrough, step 3 of 9, Turn his sound on: Norton purrs with his eyes shut, and below him are three buttons, Hear a meow, Hear him purr and Hear a chirp"></p>

**Start him with Windows:** right-click his head by the clock and tick *Start with Windows*. Untick it to undo it.

**Remove him:** untick your AI apps and *Start with Windows* in his menu, quit, and delete his folder. Two small leftovers are the folder `%LOCALAPPDATA%\NortonCat` (his volume, his size, whether voice calls are on and his last good look) and the files that start with `okay-claude` in `%TEMP%` (the log and his letters). If you connected an AI app and changed its settings afterwards, the copy ending in `.before-norton` stays next to them.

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
- **Tap Norton**, then press the orange **phone** over his head.
- **Left-click his icon** by the clock.
- **Right-click the icon** and choose Talk to Claude.

He opens a session in the Claude app if none is open. If the call can't start within about 30 seconds he tells you and offers **Try again**.

<p><img src="docs/call-tapped.png" width="300" alt="Norton with the word Ready and three round buttons floating over his head: a phone, a paw and a fish"></p>

## During a call

There is no window and no box. What is happening floats over his head in words, then what Claude says, then three round buttons.

| Button | What it does |
|---|---|
| **Microphone** | Mutes you. It fills with green when it hears you. Dark with a line through it means your microphone is off: press it to unmute. |
| **The Claude logo** | Opens Claude on your screen. |
| **Red phone** | Ends the call. |

Point at a button and he says its name.

**His headphones:** when a call starts he puts them on, and the microphone comes down with a green light. Mute, and it swings up and the light goes red. Unmute, and it comes back down. After the call he takes them off. Their colour is under *Collar and extras* on his page.

| | He says | What it means |
|---|---|---|
| <img src="docs/call-starting.png" width="200" alt="Calling Claude"> | **Calling Claude** | He is opening the call in the Claude app. |
| <img src="docs/call-listening.png" width="200" alt="Listening, with a microphone, the Claude logo and a red phone"> | **Listening** | Talk. |
| <img src="docs/call-talking.png" width="260" alt="Claude is talking, with the words of the answer"> | **Claude is talking** | His mouth moves with the loudness of Claude's voice. |
| <img src="docs/call-muted.png" width="260" alt="Claude is talking, mic off. The microphone is dark with a line through it"> | **Mic off** | You are muted. If Claude is still talking he says that too. |
| <img src="docs/call-folded.png" width="200" alt="Live, mic off, without buttons"> | **Live** | The buttons are folded away. The call is still on. |
| <img src="docs/call-failed.png" width="200" alt="Couldn't start the call, with an orange phone"> | **Couldn't start the call** | Press the phone to try again, or start it in Claude itself. |

- **Mute / Unmute** turns your microphone off and on in the call.
- **Open Claude** brings the Claude window to the front.
- **End call** hangs up.
- **Tap Norton** to fold the buttons away. The word "Live" stays. Tap again to get them back.

During a call he sits still under his buttons. He is always visible then, even if you had hidden him, so a call is never on without a sign of it.

**What Claude says, in words:** its sentences appear over his head, a piece at a time, in any language. Don't want them? Right-click him and untick *Show Claude's words*. He reads them in the call's own chat in the Claude app, so keep that chat open and scrolled to the end. Codex and Antigravity don't write them down: tick the same line and he uses Windows Live Captions for those, which opens its own caption window.

## Codex, Antigravity and other AI apps

You give an AI app a long job and go on with something else. Norton tells you when to come back.

<p><img src="docs/agent-asks.png" width="330" alt="Norton with the words Codex needs you and a round button over his head"></p>

| He says | When |
|---|---|
| **Codex needs you** | It waits for your answer or your permission. He waves a paw and the words stay until you tap him or go to the app. |
| **Codex is done** | It finished a job of 20 seconds or more. A quick answer is not news. The words go by themselves. |
| **Working: Codex** | You tap him while it is busy. |

**Show me** brings the app's window to the front. He says nothing during a call, over a full-screen film, or when you are already looking at that app.

**Connect an app:** right-click him, open *Tell me about other AI apps* and tick it. Only apps found on your PC are listed. Then restart that app once.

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
a copy of the old file ending in `.before-norton`. Unticking takes his part out again and leaves yours. The command writes one word (*work*, *ask* or *done*) to a file on your PC. It never reads what you typed or what the app answered.

**Any other agent** that can run a command works too. Tick one app first, which creates the command, then let your agent run it with its own name:

```powershell
& "$env:LOCALAPPDATA\NortonCat\agent.cmd" my-agent done
```

**Voice calls with another app:** on his page, *What he does* > *Calls go to*, choose Codex or Antigravity instead of Claude. His words and the wake phrase follow, so it becomes "Okay Codex".
This part is **new and has not been tried on a real call**: the button names come from those makers' help pages. If a call doesn't start, the names are in one list, `$VoiceApps` in `okay-claude.ps1`.

## The icon and menu by the clock

<img src="docs/icons.png" width="156" alt="Three icons: Norton's head, his head with a red dot, his head in grey with a line through it">

From left to right: **listening** for the phrase, **a call is live**, **not listening**. Windows may tuck the icon behind the small arrow; drag it out to keep it in view.

Right-click it, or right-click Norton himself, for the menu:

| Menu | What it does |
|---|---|
| **Talk to Claude** / **End call** | Starts or ends the call. |
| **Mute** / **Unmute**, **Audio settings** | Only during a call. |
| **Zoomies!** | He races around, right now. |
| **Give Norton a treat** | A fish appears beside him, see [Everything he does](#everything-he-does). |
| **Play with Norton** | A slingshot and a ball, see [Play mode](#play-mode). Again to stop. |
| **Costume** | Jetpack, Astronaut, Spaceship, Knight, Samurai, the ones you made, or **None**. See [Costumes](#costumes). Not during a call. |
| **Go climbing!** | He goes up the wall that is further from your cursor and all the way over the ceiling. If he is on a window, he climbs down its side. |
| **Stay put** / **Walk around** | Keeps him where he is, or lets him go. |
| **Hide Norton** / **Show Norton** | He still listens while hidden. |
| **Volume** | How loud his cat sounds are, from 5% to 100%, or **Off**. He starts **Off**. |
| **Size** | Makes everything smaller or bigger together: him, his buttons, his words and the fish. 50% to 300%. He changes on the spot and his feet stay where they are. There are only sizes that keep him sharp, so a screen with another display scale has other steps. Below 100% his words and buttons keep their size, so you can still read and hit them. |
| **Change Norton (design system)** | Opens his page, see [Make him yours](#make-him-yours). |
| **Voice calls with Claude** | Ticked: he starts calls. Untick it and he is just your cat: he lets go of the microphone, his Talk button goes, and he no longer looks for a call in the Claude app. Not during a call. News from AI apps, Claude too, has its own ticks below. |
| **Stop listening for the phrase** / **Listen for the phrase** | Lets go of the microphone, or takes it back. |
| **Show Claude's words** | Claude's side of the call, written over his head. |
| **Tell me about other AI apps** | The AI apps on this PC. Tick the ones he should watch. |
| **Start with Windows** | Ticked: he is there every time you sign in. |
| **Quit Okay Claude** | Stops everything. |

Stay put, hidden and not listening last until you quit. After a restart he is back to normal. Volume, size, his costume and whether voice calls are on are remembered.

## Everything he does

**You can always**

- **Tap him** to show or fold his buttons.
- **Double-tap him** and he follows your cursor: along the taskbar, onto your windows, down their sides, up the edge of the screen and along the ceiling. He goes to the nearest thing he can stand or hang on and waits beside your cursor. Double-tap again and he stays. The **paw** button and *Follow my cursor* in his menu do the same. He waits while you are on a call.
- **Pick him up:** press and drag. He hangs from your hand by the scruff and swings. Let go and he falls onto the window or taskbar below. From high up he lands, looks shocked, and washes as if nothing happened.
- **Pet him.** Move the cursor back and forth over him, without pressing. He shuts his eyes and purrs for as long as you go on.
- **Give him a treat.** Tap him and press the **fish**. Drag it onto him and he eats it and purrs. Let go of it anywhere else and he comes to get it, also up on a window.
- **Play with him.** Tap him and press the **ball**, see [Play mode](#play-mode).
- **Dress him up.** Choose a *Costume* in his menu, see [Costumes](#costumes).
- **Reach for him.** He holds still when the cursor is on him, so he is easy to tap.

**He does the rest by himself.** Nearly every habit has its own switch on his page, under *What he does*.

| | Habit | What happens |
|---|---|---|
| <img src="docs/norton-walk.gif" width="96" alt="Norton walking"> | **Walks** | Along the taskbar or the top of a window. His feet follow the ground, so they never slide. |
| <img src="docs/norton-jump.gif" width="96" alt="Norton jumping"> | **Jumps onto windows** | He crouches, leaps in an arc and lands softly. Not on maximised windows. |
| <img src="docs/norton-climb.gif" width="96" alt="Norton climbing"> | **Climbs walls** | Up the sides of the screen and of your windows, then over the edge or back down. |
| <img src="docs/norton-ceil.gif" width="96" alt="Norton walking upside down"> | **Walks the ceiling** | Sometimes he goes on, upside down, along the top of the screen. Then he lets go and lands on his feet. |
| <img src="docs/norton-play.gif" width="96" alt="Norton batting with a paw"> | **Chases the cursor** | Move it near him and he runs after it and bats at it. Take it far away and after about three seconds he gives up. After about 10 seconds he leaves it alone for a while. |
| <img src="docs/norton-pupils.gif" width="96" alt="Norton sitting, his pupils opening"> | **Watches a close cursor** | His eyes follow the cursor only while it is close to him. Far away for about three seconds and he lets it go and looks ahead again. |
| <img src="docs/norton-stalk.gif" width="96" alt="Norton crouched, his tail up"> | **Pounces** | Leave the cursor still near him. He crouches, wiggles and jumps on it. About every minute and a half at most, and not while you type. |
| <img src="docs/norton-pupils.gif" width="96" alt="Norton sitting, his pupils going from a slit to big and round and back"> | **Opens his eyes wide** | Move the cursor fast and his black pupils turn big and round, like a cat who has seen something. When it slows down they close to a slit again. |
| <img src="docs/norton-lick.gif" width="96" alt="Norton licking"> | **Licks window buttons** | He leans over and licks minimise or close. Your click goes straight through him to the button. |
| <img src="docs/norton-play.gif" width="96" alt="Norton batting with a paw"> | **Plays with corners** | At the end of a window he bats at the corner. |
| <img src="docs/norton-fall.gif" width="96" alt="Norton falling with wide eyes"> | **Slips off** | Disturb him at a corner and sometimes he falls. He lands and shakes it off. |
| <img src="docs/norton-scare.gif" width="96" alt="Norton puffed up with wide eyes"> | **Gets scared** | Move or resize his window and he puffs up and hangs on. Minimise, close or maximise it and he jumps and runs. |
| <img src="docs/norton-run.gif" width="96" alt="Norton running"> | **Zoomies** | About every 15 minutes he races back and forth and over your windows, then he needs a nap. |
| <img src="docs/norton-nap.gif" width="96" alt="Norton asleep"> | **Naps** | For a minute or two. A call wakes him. |
| <img src="docs/norton-nap.gif" width="96" alt="Norton asleep"> | **Sleeps while you are away** | After three minutes without a key or the mouse he curls up. When you are back he stretches, yawns and meows. One small nudge of the mouse doesn't wake him. |
| <img src="docs/norton-stretch.gif" width="96" alt="Norton stretching"> | **Stretches** | After every nap. |
| <img src="docs/norton-wash.gif" width="96" alt="Norton washing his face"> | **Washes his face** | When he has nothing better to do. |
| <img src="docs/norton-eat.gif" width="96" alt="Norton eating, head down"> | **Eats his treat** | Bite by bite. |
| <img src="docs/norton-purr.gif" width="96" alt="Norton with his eyes shut, happy"> | **Purrs** | After a treat, and while you pet him. |
| <img src="docs/norton-sit.gif" width="96" alt="Norton sitting"> | **Sits and blinks** | His tail sways and an ear flicks now and then. |

### Play mode

Tap him and press the **ball**, or choose *Play with Norton* in his menu. A slingshot comes up from the bottom of the screen and a ball hops out of it.

- **Drag the ball into the slingshot** and he crouches, wiggles and gets ready.
- **Pull and let go.** The ball flies and bounces off the floor, the walls and the tops of your windows. He races after it and leaps at it.
- **Drop the ball without the slingshot** and it just falls. He storms towards it, slows down when he is close, and taps it with his paw.
- **Your cursor is a toy too.** While you play he chases it every time it comes close, without the usual rest in between. You can still pet him.

After a few taps he has had enough of the ball, until you pick it up again. Press the ball button again to stop. A call, a full-screen film, a treat or *Follow my cursor* also ends it, and so does leaving it alone for a minute and a half. If Windows' *Animation effects* are off, there is no play mode.

**You can hear him**

His sound starts off. Right-click him, open *Volume* and pick a number, and he answers with a meow.

He meows a lot, like the real one: by himself every minute or two, when you tap him or pick him up, and when you come back. He purrs, chirps before he pounces, crunches his fish, hisses when his window goes, and lands with a soft thud from high up.

His costumes have sounds too. Each show has its own from the first puff of the cloud to the end: the jetpack roars round its loop, the ship hums down its beam, the knight's sword rings when it lands. After that they go with what he does in them: when you swing him, when he comes down, and when he shows off. A costume you make yourself gets the sounds of the parts you gave it.
For a meeting in another app, choose *Off* first: he doesn't know about those. *How often he meows* is on his page under **What he does**. **He makes no sound on a call he started with Claude or another AI app, while he is hidden, or while a film or a game fills the screen he hides from.**

Want the sound of your own cat? Record it as a 16-bit WAV and put it in the `sounds` folder, next to or in place of the ones there. The name says when he uses it: `meow-1.wav`, `meow-2.wav` and so on, `purr.wav`, `chirp.wav`, `hiss.wav`, `thud.wav`, `crunch.wav`. The costume sounds are there as well: `come-loop.wav` is the jetpack's show, `metal-land.wav` is the knight landing. Then restart him.

**He keeps out of your way**

- He hides when a film, a game or a presentation fills the screen.
- On the walls and ceiling of the screen, clicks go through him, and he lets go when your cursor comes near.
- If Windows' *Animation effects* are off, he sits still and does none of this.

## Costumes

<img src="docs/costumes.png" width="744" alt="Norton with a jetpack, as an astronaut, in a small spaceship, as a knight and as a samurai">

Right-click him, open *Costume* and pick one. He runs to the nearest corner, a cloud of smoke closes round him, and he comes out in it. All of him stays on the screen the whole time:

| Costume | How he comes out |
|---|---|
| **Jetpack** | He flies a loop with a trail of smoke, lands and salutes. |
| **Astronaut** | He appears out of thin air, floats down, bounces twice and plants his flag. |
| **Spaceship** | It appears and lands with nobody in it. Then he pops up. He never walks in it, he hovers. |
| **Knight** | His sword lands first. He leaps out of the smoke and holds it up. |
| **Samurai** | Two eyes in the mist, one cut, and petals fall. |

**Pick him up in it.** His cape and sword swing with him, the jetpack sputters and the ship tilts. Let go and he comes down the way his costume does: the jetpack and the ship brake with their engines, the astronaut floats, and the knight's cape opens. Then he shows it off where you put him.

He keeps it on until you choose another one or *None*, also after a restart. If something comes first, such as a call or a tap, he skips the show and just wears it. Helmets come off while he wears his headphones.
With more than one screen he uses a corner where the screens end, never an edge between two of them. With Windows' animations switched off he changes on the spot.

**Make your own.** Choose *Costume*, then *Make a costume...*, or open `norton.html` and go to **Costumes**. Press **Make a costume**, or copy one you like. Pick something for his head, body, back and paw, or a ship to ride, then how he comes back, and your own two colours if you want.
Press **Save to the app** and it is in his menu. A new costume takes about a quarter of a minute to draw. If you change his coat, every costume is drawn again, which can take a minute or more.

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

<img src="docs/coats.png" width="592" alt="Eight cats: Norton, bright orange, ginger, tuxedo, grey tabby, calico, Siamese and snow">

Norton himself, Bright orange, Ginger all over, Tuxedo, Grey tabby, Calico, Siamese and Snow. Or press **Surprise me**.

**Then add extras**

<img src="docs/extras.png" width="678" alt="Party hat, crown, flower, glasses, bandana, bow tie, folded ears and round ears">

**What you can change, panel by panel**

| Panel | What is in it |
|---|---|
| **My cat** | His name. Coat: fur, stripes, white, how much white, and the pattern (stripes, plain, patches, points). Face: eye shape (slit, big, bright, dots, small, happy), eye, iris, nose and ear colours, and ear shape (pointed, round, folded). Collar (band, bandana, bow) and charm (bell, tag). Wearing (party hat, crown, flower, glasses). Build: head, cheeks, ears, chubbiness, legs, tail. Size on the screen, and his outline. |
| **Costumes** | The costume you chose above it: its name, what he wears, how he comes back, and its colours. |
| **What he does** | Which app your calls go to. The wake phrases, and how sure he must be. Whether his buttons show by themselves, and whether he shows the app's words. Whether he tells you about other AI apps, and after how long a job. A switch for every habit. His voice: how loud, and how often he meows. Every timing: walking, running and climbing speed, how long he sits and naps, how far he sees the cursor and when he lets it go, how high the ball bounces, how often he slips, how often he gets zoomies, how fast the cursor must move before his eyes go wide. |
| **Foundations** | The colours, letters and spacing of his words and buttons. |
| **Atoms** | The lamp that lights him, his shine and shadows, the live dot, the icon size. |
| **Molecules** | The buttons: size, labels, colours, icons. **His face is painted here too:** click an eye, his nose or his mouth and paint it pixel by pixel. |
| **Organisms** | How wide his words are, how he sits, and where the parts of his face go. |
| **Templates** | Every movement: how long it takes and how many drawings it has. |
| **Pages** | Every word he says and every line in his menu. `{name}` becomes his name, `{app}` the app you call and `{agent}` the AI app he talks about. |

<p align="center"><img src="docs/painter.png" width="720" alt="The painter: one of his eyes as large squares, a list of paints beside it, and four small Nortons that change as you paint"></p>

The page looks after you a little. **Check** lists what could go wrong, such as text that is hard to read or a wake phrase that is too short. A real mistake stops the save,
and if the file ever does break, he ignores it and keeps his last good look.
The page opens in the round font Gluten. The button beside Undo changes it: **Pixel letters** is Norton's own lettering, **Smooth letters** is Clash Display, and **Round letters** is Gluten again (Gluten comes from Google Fonts and Clash Display from fontshare.com, so your browser asks that site for it; without internet you get Windows' normal font), and **Pause motion** makes everything still.

## Things to try first

| You want | Do this |
|---|---|
| Your own cat | Pick the closest coat, then change *Fur*, *White* and *Eye shape* in **My cat**. |
| Another name | *Name* in **My cat**. His menu follows. |
| Everything smaller or bigger | *Size* in his menu. |
| Only the cat bigger or smaller | *Screen px for each of his pixels* in **My cat**. |
| A cat you can hear | *Volume* in his menu. It starts at *Off*. |
| Another wake phrase | *Phrases, with commas* in **What he does**. Use two or more words and try them, some work better than others. |
| A calm cat | Switch off *Zoomies*, *Chases the cursor* and *Licks window buttons* in **What he does**. |
| A cat who stays down | Switch off *Climbs walls*, *Walks the ceiling* and *Jumps onto windows*. |
| A wild cat | Set *Zoomies about every* to 3 minutes. |
| Other colours for his words and buttons | Change *Words*, *Line round them* and *Button* in **Foundations**. The page tells you if the text is readable. |

<p align="center"><img src="docs/evening.png" width="600" alt="Norton in the evening garden, with stars and a moon. He says: Claude is talking"></p>

## Privacy

- "Okay Claude" is recognised on this PC, offline. This project saves no audio and sends nothing.
- He lets go of the microphone while a call is on. What you say in a call goes to Claude, through Claude's own app.
- His mouth follows one number, how loud the Claude app is, from Windows' volume mixer. After a call he also logs how loud the loudest other app was, as a number without its name. No sound is recorded. He reads it only during a call. The green in the microphone is the same kind of number for your microphone: how loud, never what you say.
- With Claude's words on, he reads the sentences Claude writes in the call's chat, only during a call, and shows them. They are not saved or sent anywhere.
- From your other AI apps he gets one word each time: working, needs you or done. Only from the ones you ticked, and never what was written.
- To know that you are away he asks Windows one thing: how many seconds ago the last key or mouse move was. Not which key.
- A small log, `%TEMP%\okay-claude.log`, holds times, scores and results. Never what was said.
- If he ever mishears, a real call starts. You will see it: he sits up, his buttons appear and his icon gets a red dot. **End call** stops it.
- His page asks the internet for one thing only, its letters: Gluten from Google Fonts when it opens, and Clash Display from fontshare.com if you press **Smooth letters**. Press **Pixel letters** and from then on it asks for nothing.

## When something isn't right

| What you see | What to do |
|---|---|
| He doesn't hear "Okay Claude" | Is the icon grey? Tick *Voice calls with Claude*, or choose *Listen for the phrase*. Check the microphone in Windows' sound settings. Then lower *How sure he must be* in **What he does**. |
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
| `okay-claude.ps1` | The app, in Windows PowerShell: hears the phrase, moves the cat, draws his words and buttons, presses Claude's buttons. |
| `agents.ps1` | Connects other AI apps, and disconnects them. Run it by itself to see which are connected. |
| `desk.cs` | Knows where the screens and window edges are and how loud Claude is. Compiled when he starts. |
| `start.cmd`, `stop.cmd` | On and off. |
| `costumes/` | The way from his menu to the costumes on his page, and a check that draws every costume in every pose. |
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
- on 31 December 2026, his sounds, sleeping while you are away, pouncing, treats, petting and the 75% size: 30 checks on pretend windows, with the sounds switched to silent, and all the older checks again;
- the same day, the fish with a real mouse, his eyes going wide at two sizes (9 checks each), and a review for bugs and security: a broken or changed `norton.html` can't start anything, and his part of another app's settings goes in and comes out without touching yours;
- his news about AI apps (22 checks), and connecting and disconnecting all seven on a pretend user folder: nothing that was there got lost;
- the real OpenCode and the real Claude Code telling him about a turn (for Claude Code the turn ended in a sign-in error, so "needs you" was not seen for real);
- 54 spoken phrases in two voices: the right ones wake him, similar ones like "Okay Google" and "Okay, cloudy" don't;
- every state, in pictures, and his words and buttons in 108 combinations of state and place: never cut off, never off the screen, never over his face;
- the same day, costumes: every costume in all 32 poses, drawn and checked by a script. On the real screen: the shows at both corners, from a wall, from a window and with a pretend second screen, seven ways to interrupt one, and ten changes in a row. After that, one by one in every costume and in none: picked up, swung, dropped from high, from low, at the edge and onto a window, tapped, petted, fed, zoomies, naps, up the wall and along the ceiling, up a window, following, another size, a pretend call, and picked up in the middle of a change. The slingshot game, hiding and a pretend second screen in none, the ship and a costume of our own. All of him stayed on the screen, and pictures of the real screen show no flash between his film and him. A costume made on the page was saved to a stand-in file and then worn, so the browser's own save window is still to try. A show plays at 30 pictures a second, fewer when the PC is very busy;
- a real full-screen window: he goes away and comes back. In real calls he hears how loud Claude is, which is what moves his mouth;
- the page: the walkthrough with a keyboard, saving, undo, the panels, phone width, with motion off, and no faults from an automatic accessibility check.

He usually takes a step every 17 ms. An earlier version, kept moving almost all the time, used about 18% of one processor core; he uses less when he rests.

**Still to try for real:** petting and carrying him with a real mouse, a costume during a real call, a second screen and other display scales, Claude's words in a real call, voice calls with Codex or Antigravity, and a start right after a PC restart. Codex, Antigravity, Cursor, Gemini CLI and Copilot CLI: their hooks follow the makers' documentation.

**Known limits:** he was only checked on a screen at 100% display scale. On a second screen with another scale, Windows may stretch him and make him look soft. The app he calls has to be in English. Two sessions of the same AI app count as one. A party hat loses a few pixels while he pulls himself over an edge.

## Licence and credits

**The code is free to use, the cat is not.** The full text is in [LICENSE](LICENSE).

| | |
|---|---|
| **The code** | MIT licence. Use it, change it and share it, also in your own projects. Keep the notice. |
| **Norton himself**: his drawings, and his letters (*Norton Pixel*) | © 2026 Varul Verma, all rights reserved. Run him and change him for yourself as much as you like. Ask first before you share him or use him in something else. |

Building your own desktop pet on this code? Go ahead, and draw your own animal.

- Norton, his garden and his letters (*Norton Pixel*) were drawn for this project.
- *Gluten*, the Round letters, is by Etcetera Type Co, under the SIL Open Font License. It is not in this repo: the page gets it from Google Fonts.
- His sounds are real cats, from [BigSoundBank](https://bigsoundbank.com) by Joseph Sardin, public domain (CC0): sounds 98, 436, 1114, 1882, 1889, 1891, 1895 and 1897, cut and some made a little deeper. The thud was made for this project, and so were the costume sounds: `sounds/make-costumes.py` makes them from noise and sine waves.
- The settings panel is [DialKit](https://github.com/joshpuckett/dialkit) by Josh Puckett, MIT licence. The notice is inside `norton.html`.
- Claude is a product of Anthropic. Codex, ChatGPT, Antigravity, Gemini, Cursor, Copilot and OpenCode belong to their makers. This project is not affiliated with or endorsed by any of them.
