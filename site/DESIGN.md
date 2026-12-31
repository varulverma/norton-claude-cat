# Norton's website: design record

One landing page for Norton, local first. Made with /awwwards, 30 December 2026. Rules: `../vrl.json`, `personality.md`.

## Concept card

- **Idea:** the page is his screen. Every section is a window, and the cat lives on them.
- **Metaphor:** the product itself. Scrolling moves his windows, so he does what he does on a PC when you move one: he puffs up and holds on.
- **Signature:** one cat for the whole page. He sits on the letters of his own name, climbs the side of the section you read, and lives on the bar at the bottom.
- **Second thread:** the page lasts one day. 08:00 in the first frame, 22:30 at the end, when his name comes back and he sleeps on it. One variable (the hour) drives sky, sun, land, clock and the light on his fur.
- **Emotion:** "oh, he is on the page".
- **Motion verb:** hop and land. In steps, never blurred.
- **Screenshot:** Norton sitting on the big N of NORTON in the garden.

Runners-up: "a day in the garden" (kept as the second thread) and "zoom from one pixel to the whole cat" (kept for the section about how he is made).

| | Original | Fit | Feasible | Portable (low is good) |
|---|---|---|---|---|
| The page is his screen | 4 | 5 | 4 | 1 |
| A day in the garden | 3 | 4 | 5 | 3 |
| One pixel to the whole cat | 4 | 4 | 3 | 2 |

## System

- **Colour:** ink #2B1D57 (31 December 2026, the designer: no black for text; it is the indigo the night window already had, 8.4:1 on the darkest day sky, 14.8:1 on white, 7.1:1 on orange; Norton himself keeps his #1C0B1B outline), window #FFFFFF, soft #5C4862, line #D9E5EA, orange #FD9D2E (the main action: Download, Take him home, Talk to Claude in the rehearsal), sun #FFCF5C (where you are). Windows are white, not cream. The sky and the grass bring the rest.
- **Type:** Norton Pixel, one family, drawn for him. Only at 20, 30, 40, 60 and the name at whole tens, where it is sharp. "Smooth letters" switches the page to Clash Display (31 December 2026, the designer), 600 for titles and 450 for text, a little open so it stays readable at 18 px. It comes from fontshare.com and only when somebody asks for it: its licence keeps the file out of a public repo. Offline: Segoe UI. The same button then goes on to "Round letters", Gluten by Etcetera Type Co (31 December 2026, the designer), at the same sizes and weights, from Google Fonts (OFL), and then back to the pixels. **The page opens in Gluten** (31 December 2026, the designer: make Gluten the default); the pixel letters are one press away. The choice is kept under `nortonLetters`, a new name, so an old kept choice does not hide the new start.
- **Grid:** everything is a multiple of 3 px, one of his pixels. Windows are at most 1120 wide, so he has room to climb beside them.
- **Shape:** square, 3 px ink frame with the corner pixel left out.
- **Top (31 December 2026, the designer: the same header layout as Better Things):** Varul's face on the left, his work at varulverma.com behind it, the cap at rest and the hair on hover. In the middle Norton's mark, back to the top: only his face (no box), with NORTON on a gold tag where the bell hangs on his collar (31 December 2026, the designer). It is drawn from his own model, so it changes with his coat. He blinks, smiles when you point at him, opens his eyes wide at a fast cursor or over Download, meows when pressed and sleeps on the last screen. It steps aside while you scroll down. On the right the letters switch (where Better Things has its light and dark switch), Docs and Download. On a phone: Docs. The row has no bar behind it. Under 1320 px it steps aside while you scroll down.
- **The bar he lives on (same day, the designer: floating, Norton in the middle, moving around it):** it floats in the middle at the bottom. Its top edge is his shelf, and the orange on it is how much of the page's day has gone. Four places on each side (Why, Features, Calls, Behaviours, and Make yours, Add to him, Docs, Story), a yellow mark that slides to where you are, and a little sky in the middle, which opens his menu: the sun crosses it, then the moon comes up and fills in six phases, and it runs back when you scroll up (the designer, instead of the clock). A button at the right goes back to the morning. On a phone: Menu, the clock, Get him.
- **Hover:** a main button makes his ears come up behind it. Links in the bar hop. A habit row plays the habit. Nothing else.

## Decisions

- **The first screen is centred and arrives** (31 December 2026, the designer): two lines under his mark, then buttons, facts and note. Each piece hops up and lands, top down, and his name grows out of the grass: 0.9 s, once, in steps, nothing with reduced motion. The clouds moved out of the way of the words. A phone on its side keeps words left, name right: there is no height to stack them. Small phones drop the second button and the GitHub link, or the words stand in his name.
- **No framework and no libraries.** The project is plain files. One script, one clock (one `requestAnimationFrame` loop), native scrolling. GSAP and Lenis would add weight and nothing he needs.
- **One source.** `build.mjs` takes his drawing code, data and letters from `../norton.html` and the docs from `../README.md`. Nothing about him is written twice.
- **Big on the first and the last screen, small while you read.** He lives on the bar, over the lowest lines of the page, so there he is drawn at two pixels instead of three. From the bar he goes up to windows and to the letters of his name, and comes back.
- **In the air he is behind the windows.** So a jump or a fall never covers a word.
- **Nothing in the sky passes behind a sentence.** The sun and moon rise and set in the right margin (without a margin: in the open sky of the first and last screen). Clouds hang in the gaps between windows. Stars stay beside the text column.
- **At night he is dimmed** like the garden, and at the last screen he comes up asleep with his name. He opens his eyes when you reach for the download, and gets up when you go back to the morning.
- **His words and buttons float above his ears**, beside him on the first screen, so they never cover the button. No box behind them (30 December 2026, the designer: no callout, only floating buttons and words). The words are white with a dark line that closes the gaps between the letters, so they stay readable over a page of text. The call rehearsal uses his real buttons from `norton.js`.
- **Download stays at the top right.** On a phone a Windows file is no use, so there the main button is "Send it to my PC" (share, or copy the link).
- **The grass covers less than half a letter pixel**, or an o reads as an n.
- **His first words say what he is for:** "Say Okay Claude, and I start your call." They show only if there is room above him, and go after 9 seconds or when you scroll on.
- **The paper follows the hour:** the docs window is warm, the last window is dark. Code is set in a plain monospaced face, and Smooth letters sits beside Open all.
- **The app news keeps one line in Privacy.** It is in the ZIP, so what it reads has to be said.
- **Letters inside the stylesheet** (5 KB), so nothing shifts when they arrive.
- **Accepted checker notes:** the 3 px lines on one side of a block are section rules and dividers between panels, not accents on cards.
- **No loader.** The words are there at once, he drops in when he is ready.
- **Everything is in the docs** (the designer, 31 December 2026): all topics of the README, in four groups, also the news from AI apps, which was parked before. "What comes next" says how little of that has been seen for real.
- **The words are in the designer's own voice** (31 December 2026, /vrl-voice, first person). `CONTENT.md` holds every word on the page to read, made by `build.mjs`.
- **Icons** are his own pixel ones from `norton.html` plus a few in `build.mjs`; only GitHub's mark is a real logo (Octicons, MIT). The guide on GitHub uses the same ones as SVG.
- **Eyes:** a slit, and big and round for a moment when the cursor moves fast, on the page too.
- **Rehearsal buttons are named "Rehearsal: ..."** so the app can never take them for a real call's buttons.

## Checks

`node site/build.mjs` stops if the README, `norton.html` or the page no longer fit together. Checked by script in Chrome on 30 December 2026: every control at 1440 and 390, all ten habits, the taken-home file, both sharing ways, 75 Tab stops, eleven screen sizes, reduced motion, and the two recipes under "Add your own" followed on a copy.

Not checked: real phones, Safari, Firefox, a screen reader.

## Sections

| Hour | Section | Layout |
|---|---|---|
| 08:00 | His name | Poster: letters on the grass |
| 09:30 | Why I made him | Large words on the open sky, three steps |
| 10:15 | Features | An index of ten, each opens its page in the docs |
| 11:00 | A call | A stage you can use, steps beside it |
| 13:00 | Behaviours | A real window to play with, an index of habits |
| 15:30 | How he is made | Drag the sun, real numbers |
| 17:00 | Make him yours | Workshop, ends in a file to take home |
| 18:30 | Docs | Index and topics, from the README |
| 20:30 | Add your own | Three recipes, what comes next |
| 22:30 | Good night | His name again, he sleeps on it |

31 December 2026: in the rehearsal call he puts his headphones on, and his microphone goes up when you mute. The red mark beside the words is gone. The 23 scripted checks passed again at 1440 and 390.

The story is a second page, `../story.html`, made from `STORY.md`: how he was made, what changed on the way, and why: a side quest, because the designer loves cats.

## Where it lives

https://norton.varulverma.com, on Cloudflare Pages (project `norton-claude-cat`). It serves this repo as it is, with no build step there, and publishes every push to `main` by itself. So after a change: run `node site/build.mjs`, commit, push. Security headers are in `_headers`.
