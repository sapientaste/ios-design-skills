# A weak picture → a ready prompt in the app's own style

Code is good at charts and simple shapes. Plants, food, people, animals, scenes and mascots drawn in code nearly always look
assembled. So offer an image tool, and do the hard part: a prompt that already matches the app.

## 1. Ask once
> "The <picture> is what makes this screen look unfinished. Good pictures come from an image tool, not from code. Which one can I
> use? 1) ChatGPT (recommended; I give you the prompt, or run it for you if you have Codex) 2) another image tool you have
> 3) I redraw it in code: simpler and plainer."

Several weak pictures: one question for all, then one prompt each, same style block, only the subject changes.
Their own artwork, logo or photo is never replaced without a clear yes.

## 2. Read the style from the app, don't invent one
Look at the captures and the theme file, and write these down first:
- **Colours:** the exact hex values used in the theme (main, its darker step, second colour, page). No code? Zoom in and read them from the capture, never guess. Real things keep their real colours, in the app's shades.
- **Line:** no outline, or an outline of a certain weight and colour. Copy what the app's other pictures and icons do.
- **Shading:** flat, two flat tones, soft, or 3D. If nothing in the app decides it: two flat tones.
- **Shape:** round and friendly, or sharp and exact. Follow the corners and the font.
- **What it must say:** the state on this screen ("1 of 4 done: a young plant, not a finished one"), not only the object.
- **Place:** how many points wide it is shown, and what is behind it in light and dark.

## 3. Fill this in and hand it over, complete, in one block
```
A single <thing>, for the <screen> of <what the app does>. What it shows now: <state in one sentence>.
<Two or three sentences on how it is built: its parts, how they join, their sizes against each other.>
Style: clean <flat vector / soft 3D / ink line> illustration for a modern iPhone app. Few big shapes with confident, smooth curves,
<rounded / crisp> corners, <no outline / a 3 pt outline in #......>. Each colour has <one flat tone / two flat tones: the base and one
darker step on the right side>, light from the top left. No texture, no gradient, no gloss.
Use only these colours: <part> #...... with #......, <part> #...... with #......, <part> #.......
Front view at eye level, straight and centred, the whole thing visible with an even empty margin.
Transparent background PNG, <1:1>, 2048 x 2048. No ground, no shadow, no box, no frame, no text, no watermark, no sparkles.
```
- No angle brackets left in it. Never name a living artist, another app or a brand.
- Mascot: add its mood and pose, "the same character as in the attached picture" for the second pose, and attach the first.
- Full-screen scene: 9:16, say where the calm empty area for text is, and drop the transparent line.
- A thing that grows or changes: one prompt per stage, "same pot, same size, same position", with stage 1 attached.

**Who runs it**
- They paste it at chatgpt.com and save the picture into the project as `.slopcheck/<name>.png`.
- Codex on this Mac and signed in (`codex login status`), and they said yes: `codex exec --skip-git-repo-check -s workspace-write "Use your built-in
  image tool once, not code. Save the picture as <absolute path>.png. <prompt>" < /dev/null`. It takes a minute or two and uses their ChatGPT
  plan. Only the prompt text is sent, never their screenshots.

## 4. Put it in properly
1. **Check it is really see-through** (`sips -g hasAlpha <file>`), then trim the empty margin, or it will look too small. The tool may return
   about 1250 px instead of 2048: fine up to about 400 pt wide, ask again for anything larger. A white or pale box
   around it → ask for the transparent version again.
2. Add it to the asset catalog (or the Expo assets folder) at 3 times the size it is shown.
3. Show it whole (`.scaledToFit()` / `contentFit="contain"`), standing on something or on the plain page. Take away the leftover blocks behind the old one.
4. Keep what the old picture did: if it changed with progress, moved or opened something, that must still work. If one still picture can't do that,
   say so before you swap it, and ask for the other stages.
5. Give it a spoken description, or hide it from VoiceOver when it is only decoration.

## 5. Look again
Run the check once more and compare the close-ups. All must be yes: named in one second at thumb size · looks right on the dark page too · no
box or halo · same colours as the app · nothing meaningless behind it. Two tries with the tool and still wrong → say what is wrong and let them choose.
