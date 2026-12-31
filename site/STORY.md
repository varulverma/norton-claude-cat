Now there is a cat on my screen. He walks on my windows, and when I say "Okay Claude" he starts the call. This is how he got there.

## It started with one phrase

I wanted to say "Okay Claude" and just start talking, the way people say "Okay Google". Windows can listen for a phrase by itself, without internet. So the first version was one script that hears the words and presses the call button in the Claude app.

It worked, but then a call was on and nothing on my screen said so. Was it listening? Was my microphone off? A voice has no face.

## Then he became my cat

Norton is my real cat. He is white with some light orange, and Claude's colours are orange and white too. So each time I open Claude, it feels like I'm talking to him. I really wanted to see him there.

The first one was simple, half orange and half white with a collar. Then I saw how much detail a small pixel cat can have, and I wanted mine to look like that. His eyes came last. The real Norton has dark yellow eyes with a black slit, and when something moves fast they go big and round. Now this one does that too.

<p><img src="docs/norton-pupils.gif" width="144" alt="Norton sitting. His pupils go from a slit to big and round, and back"> <img src="docs/norton-stalk.gif" width="144" alt="Norton crouched, his tail up, ready to pounce"> <img src="docs/norton-wash.gif" width="144" alt="Norton washing his face"></p>

## He is 3D, but you see pixels

Norton is a small 3D model made of egg shapes, with one lamp on him. Every movement bends those eggs a little, and each moment is drawn as pixels, {{wide}} of them wide. He has {{movements}} movements and {{drawings}} drawings.

When you save a change, all of them are drawn again and packed into one picture. The app only plays that picture. That is why he has real light and shadow and still doesn't ask much from the PC.

## All of him is in one file

I like design systems, so I made him one. `norton.html` holds his colours, his face, his movements, his words and his buttons, from one pixel in his eye up to a whole page. You open it, change something and see it on him at once. His letters are in there too. They are a small pixel font, drawn for this project.

<p><img src="docs/painter.png" width="720" alt="The painter: one of his eyes as large squares, and four small Nortons that change as you paint"></p>

## Then I kept adding cat things

He plays with the cursor. He licks the close button. He gets scared when you move his window, and sometimes he slips off the corner. He has zoomies. Also, he climbs the walls and walks over the ceiling, and if you plug in another screen he goes to look at it first.

The first movements looked choppy, so I went back to how a cat jumps. Now he crouches, leaps in an arc and lands on his feet, and he takes a step about every 17 milliseconds.

<p><img src="docs/norton-climbing.gif" width="650" alt="Norton walks across a garden, climbs the wall, walks upside down along the ceiling, drops and lands on his feet"></p>

## The small things I changed my mind about

- **The box over his head is gone.** First his words were in a cloud with a border. It covered too much. Now only the words and round buttons float there.
- **He got smaller.** He is about two thirds of his first size, and you can pick another size in his menu.
- **He wears headphones on a call.** Mute, and the microphone swings up and its light turns red. So I see it without reading anything.
- **His sound starts off.** The sounds are real cats and I like them, but nobody should get a meow in a meeting they didn't ask for.
- **Your click goes through him.** He can lick the close button, and you can still close the window.

## How I worked on it

I made him with Claude. I said what I wanted, often by voice, then looked at him on my own screen and said what was wrong. Claude wrote the code and tested it on pretend windows first, so my own windows were safe. Before this version we went through all of it again, for bugs and for things somebody could misuse, and fixed what we found.

His settings panel is [DialKit](https://github.com/joshpuckett/dialkit) by Josh Puckett. His sounds come from [BigSoundBank](https://bigsoundbank.com) by Joseph Sardin.

## It's a side quest

Norton is a side quest, because I love cats. And why not?

The real Norton does a lot more than this, so I will keep adding. What does your cat do that he should learn? [Tell me](https://github.com/varulverma/norton-claude-cat/issues/new?title=Idea%20for%20Norton).
