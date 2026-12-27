# The look review: judge the screen like a designer

The script finds what can be measured. This part finds what makes a person say "that looks off". Use your eyes, on the
pictures in `.slopcheck/`: `look-1-top.png`, `look-2-middle.png`, `look-3-bottom.png` (close-ups), `look-small.png` (the squint
test), `dark.png`, `large.png`. Open every one. A whole-screen picture alone hides most of these faults.

## Rules for a finding
1. **Point at it.** Name the thing and where it is ("the round green shape right of the stem"). If you can't point, drop it.
2. **Say why it looks wrong in one plain sentence**, then the exact change: old → new, with a value where one exists.
3. **Try to prove yourself wrong.** Look again. Is it a deliberate brand choice, the person's own content, or a system part of iOS? Drop it.
   System parts: the floating tab bar and its black or white unselected icons, the glass round buttons and their shadow, switches, the keyboard.
4. **At most six findings**, the ones a stranger would notice first. No taste-only remarks ("could be more modern").
5. Nothing wrong in an area is a real answer. Do not fill the list.
6. Say only what you saw or read. "It has no bottom inset" needs the code; from a picture alone, say "check that it scrolls clear".
7. Never propose removing a feature, a number or a screen, a new brand colour or a new layout as a "fix" for one small fault.

Mark each one **Fix** (looks broken or unprofessional) or **Polish** (fine, could be better). Order: what is biggest on the screen first.

## 1. Pictures (look here first: a weak picture spoils a good screen)
For every drawing, illustration, mascot, photo or empty-state picture, ask:

| Ask | It is a fault when |
|---|---|
| Can I name the thing and its state in one second, also at thumb size? | you need the title to know what it is |
| Is it built like the real thing? | a ball stands for a leaf or a bud, parts don't join, a stem starts in the wrong place, one part is far too big |
| One viewpoint, one light? | the top is seen from above and the body from the front; shade is on different sides; a seam or step shows where shapes meet |
| Is it finished? | pale half-see-through lines on a grey page: it reads as a placeholder, not as a picture |
| Drawn, or assembled? | plain circles, rectangles and one-curve lines left as they are, a white dot for "shine" |
| Does it stand somewhere? | it floats, or it sinks into a bar or box that means nothing |
| Is everything behind it on purpose? | leftover blocks, bands or columns that show nothing |
| Does it match its neighbours? | flat next to glossy, thick outline next to none, colours found nowhere else in the app |
| Is it clean? | a pale box or halo around it, blur, watermark, stretched, cropped by accident |
| Is it the right kind of picture? | an icon or emoji where a picture belongs; the same picture used for two different jobs; a grey placeholder |

Two or more "yes, fault" on one picture → do not patch it shape by shape. It needs a new picture: go to `picture-prompt.md`.
Fine as code: charts, rings, maps, simple patterns. Needs an image tool: people, animals, plants, food, scenes, mascots, objects with character.

## 2. Colour pairs
- **Judge the two modes apart.** LIGHT: ticks, icons and labels on green, red, orange, blue, teal are white, and the fill gets deeper until white
  reads (3:1 for icons and bold text from 17 pt, 4.5:1 for smaller text). Black there looks dirty; it belongs only on yellow, lime and pale fills.
  DARK: a bright green, teal, blue or orange with a black label or tick is right, real apps do it. Leave it. Never darken a bright dark-mode
  colour to put white on it: it goes muddy.
- The same action has the same colour everywhere. Done = one green, not two.
- Colour means something: action, selected, status, or the picture. A coloured thing with no job → neutral.
- In a chart or a list, one colour means one thing: a bar that is sometimes the category and sometimes the warning tells neither.
- One main colour does the work. Tinted boxes, tinted text and tinted icons together are three too many.
- Red, green and amber are for small status marks, not big blocks.
- In dark mode: no pure copy of the light picture glowing on black, no grey text that disappears, no white box left behind.

## 3. What leads (use `look-small.png`)
Squint. The first thing you see must be what the person opened this screen for.
- Two things equally loud → make one at least twice as strong (size, weight or colour), and quiet the other.
- The loudest thing is a decoration, a badge or a helper card → it loses its fill first, then its size.
- More than one filled main button → one stays filled, the others become plain.
- Everything the same size and weight → one large, one medium, the rest body.
- The picture takes the screen and the thing to do is pushed off the bottom → smaller picture.

## 4. Spacing and lines
- One left edge. Title, cards, rows and buttons share it; a 2 to 6 pt slip looks like a mistake.
- Closer means related: a heading is nearer to its own content than to what is above it.
- Inside a pill or card, space is even; text never touches an edge or a curve. A circle inside a capsule has the same gap on all sides.
- Rows are 52 pt or taller, tap areas 44 pt.
- At rest nothing readable sits half under the tab bar or a floating button; the last row can scroll clear of it.
  A list that fades out under a floating bar and scrolls on is normal: scroll it, or read the code, before you call it covered.
- Empty space inside a control you slide, lift or drag is its travel: it belongs there. Ask what the thing does before you call it a gap.
- A big empty hole with the content squeezed elsewhere → move the space, do not fill it with decoration.

## 5. Corners, lines and shadows
- Nested corners: inner radius = outer radius − the gap. The same radius on both looks wrong.
- One way to separate a card: a fill, or a hairline, or a soft shadow. Two or three together → keep one.
- Shadows are soft and low. A dark, wide or coloured shadow, or a glow → remove.
- See-through glass is for bars above moving content, not for cards on a flat page.

## 6. Icons
- One family, one weight, one size in a row. A filled icon beside thin ones → match them.
- The icon shows the row's own thing. If it would fit any app (bolt, star, sparkles, shield) → a specific one, or none.
- A rainbow of icon squares on a home screen → one tile colour.
- Text beside an icon is centred on it. The icon is not in a second box inside a box.

## 7. Words
- Every fact once, also in different clothes: a ring saying 2/5, a title saying "2 of 5 done" and a line saying "3 left" are one fact. A line that repeats its heading goes.
- Headings name the person's thing ("3 plants need water"), not a mood ("Your journey").
- One name per action through the whole flow.
- No made-up proof: user counts, stars, quotes or awards without a source.
- Example data looks real: uneven names, uneven numbers, one long one.
- No full stop after a heading. No "Tap here to…".

## 8. States (check what you can open quickly)
- Done, selected and off are told apart by more than colour. A finished row stays readable: grey it a little, or strike it, not both and faint.
- Empty: a picture or a clear line, and the one button that fills it.
- Largest text (`large.png`, worth a slow look, the script only sees part of it): nothing covers the thing people must check or change, rows grow, nothing is cut or overlapping, buttons still on screen.

## 9. Last look
Cover the app's name. Could this be any app? If yes, say what is missing in one line: the one picture, number or moment only this app
would have. This is a remark for the end of the report, not a finding.

## Fixes that often go wrong
- **Panel over content at the largest text:** a bottom panel that grows with its text swallows the page. Keep it under about 40 % of the screen:
  let its label shrink a little or sit beside the button, and leave the page behind it scrollable to its last row. If a slide or drag needs height,
  shrink the empty travel before anything else.
- **Muddy dark mode:** a bright colour darkened for a white label goes brown or grey. Keep it bright, with its black label.
- **Hint text as dark as real text:** the hint in an empty field must still look empty. Aim for just about 4.5:1, not more.
- **Two weak buttons:** taking the fill off the second button is right, but it keeps a 44 pt tap area.
- **A new picture beside old ones:** if the app has other drawings, the new one follows them, or they all change together.
