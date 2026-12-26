# Reading a reference

The blocky builds that stop people scrolling were made with references open. Memory keeps the subject and loses what made it work: how dark it was, how few hues it had, how big the biggest shape was. So measure.

## 1. Look first

Answer these in words before running anything:

- What is the one thing you look at? Where in the frame is it, and what points to it?
- Squint. What are the three or four big shapes, and which is the darkest?
- Where does the light come from? Which way do shadows fall?
- What is the smallest block you can see, compared with a door or a person?
- What moves, or looks as if it should?

## 2. Then measure

```
python3 scripts/reference.py sheet picture.jpg --out ref.png
```

Crop off phone chrome, borders and captions first with `--crop x0,y0,x1,y1` (pixels, or fractions of the picture). It prints something like this:

```
dark 82%  middle 14%  light 3%   |   azure owns 81% of the colour, far side of the wheel 19% (mostly orange)   |   saturation 0.57
colour plan: a main hue, answered by its opposite
```

| Line | Use it for |
|---|---|
| dark / middle / light | which preset to start from, and how many lamps |
| who owns the colour | the family that gets the biggest surfaces, and the haze colour |
| far side of the wheel | the answer hue: trees against ground, lamps against walls |
| saturation | how strong the base colours are. High saturation in walls is the most common mistake |
| palette | a starting palette. These are *lit* colours, so take the middle of a surface, never its highlight or shadow |

The saved page has a numbered grid. Use it for proportions: "the house is 7 squares wide, the tree next to it 11 tall" turns into studs as soon as you decide that a door is 7 studs high. The blocked-out version beside it shows the masses without the detail. Your block-in should look like that.

## 3. Write the plan

Five lines, so that every later choice has something to answer to:

```
Owner hue    dark teal air and walls, four fifths of the picture
Answer       amber lamps; one pink sign as the odd one out
Values       80 dark / 16 middle / 4 light; only signs and windows are light
Silhouette   tall block back left, stepping down to a water tower on the right; front is open
Light        neon preset, moon back-left; street lamps with cones; canal doubles the lights
```

## What good references measure like

From a set of blocky dioramas, night streets and sunny builds, run through the same script:

| Kind of picture | dark / light | Who owns the colour |
|---|---|---|
| Sunny gorge or island | 1% / 82% | one side of the wheel about 60%, the opposite 40% |
| Dusk or overcast street | 40% / 12% | nearly even between a warm and a cool, saturation about .30 |
| Night street, small diorama | 56% to 61% / 2% to 6% | even warm and cool with low saturation, or one hue above 90% |
| Night city from above | 25% to 37% / 6% to 8% | cool 70%, warm 25% |

Two patterns keep coming back. Either one hue takes 85% or more of the colour and a tiny accent does the rest, or two opposite hues share the picture and the *saturation drops* to about .30 so they do not shout at each other. Four hues at full strength is what amateur builds look like.

## Video and games

Pull one still per location, not one per second, and measure each:

```
ffmpeg -i clip.mp4 -vf "select=gt(scene\,0.15)" -fps_mode vfr shot%02d.png     # lower the number for more stills
```

What to take from it:

- **Palette changes by place.** One location, one owner hue. The change of hue tells the player they have arrived somewhere new.
- **Depth is a ladder.** Far layers take the haze colour and are the palest; near layers go almost black. The subject stands where the two meet.
- **Every light has a reason.** You can point at the lamp, see its cone, and see its spill on the ground.
- **Water moves in few frames.** Step through a loop and count: three or four poses, about ten a second.
- **One loud thing per place**: one sign, one red machine.

A side-on game is just as useful as a 3D one for this. You are borrowing its colour, light and layering, not its camera.

## 4. Compare after every render

```
python3 scripts/reference.py compare picture.jpg render.png --out cmp.png
```

It prints both plans and a list such as `light area 76% against 63%: fewer or dimmer bright surfaces`. Fix the biggest gap first, and change big surfaces before the colour grade. Numbers within about ten points are a match; after that, judge shapes by eye with the side-by-side page.

## Whose work is it

A reference teaches structure, palette and light. Rebuilding somebody's exact scene, character, logo or lettering is copying it, and it also makes for a duller build. Keep the plan and change the content: a different hero object doing the same job in the frame, your own signs, your own layout. If the person asks for an exact copy of a known character or brand, say you will match the mood with an original design.
