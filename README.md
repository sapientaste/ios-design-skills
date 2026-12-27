# iOS design skills for Claude Code, Cursor and Codex

**Your AI wrote the app. These two free skills make it stop looking and moving like it.**

| Type | What it does |
|---|---|
| **`/slop-check`** | Looks at your real running app and tells you what makes it look AI-made. Then fixes it. |
| **`/smooth`** | Films your animation, measures the film and tells you why it feels cheap. Then fixes it. |

For **SwiftUI, Expo and React Native**. No account, no key, nothing sent online by the checkers.

## Install both, one line

```bash
npx skills@latest add sapientaste/ios-design-skills --skill '*'
```

Works with Claude Code, Cursor, Codex and other tools that read skills. Inside Claude Code you can also type:

```
/plugin install ios-design-skills --marketplace sapientaste/ios-design-skills
```

Then open your app in the iOS Simulator and type `/slop-check` or `/smooth`. You need a Mac with Xcode.

---

## `/smooth`: AI writes animation blind. This one watches it.

Most animation skills are a page of advice. Your AI reads it, writes a spring, and never sees the result.
`/smooth` records the Simulator, goes through the film frame by frame and gives you numbers:

```
Move 1: 1050 ms long, 90 % done at 883 ms
✗ Too slow: 90 % done at 883 ms. Aim for 450 ms or less

✗ Comes in 8 pieces over 2617 ms. One wave instead: 30 ms apart, first 6 only
```

Tried on a habit app: adding the first habit made the "Today" title vanish for a third of a second and snap back. Nothing in the
code looked wrong. The film showed it, and the fix kept the title in place.

It also saves a **film strip** of every move, so your AI sees what you see: two titles on top of each other, a card that jumps,
a gap where nothing is on screen.

**It finds** 15 habits in the code: too slow · linear, like a robot · grows from nothing · held together by timers · waterfall lists ·
jelly wobble · never rests · `.animation` without a value · no answer to a touch · running on the busy thread · ignores Reduce Motion ·
no haptics · a different speed for every move · waits before it moves · buzzes twice.

**It fixes** with 12 finished moments, one file you own (`SmoothKit.swift` or `SmoothKit.tsx`):

press · choose · done · count · open in place · arrive · next step · send · error shake · loading · throw a card · undo

Each one has a Reduce Motion version, and they were tuned by filming them with this same tool.

**Say it in your words:** "this feels slow", "make it less bouncy", "the list jumps", "add animation to this screen".

---

## `/slop-check`: does your app look AI-made?

It looks at your real screen in light mode, dark mode and the largest text size.

```
Slop Check: 3 of 11 measured, 4 seen · Home

What to fix first: the plant. It is the biggest thing on the screen and it is built from plain
circles: a green ball stands for a leaf, and a grey column runs behind it for no reason.

✗ Black on a strong colour (light mode): 1 black mark on #58C800 → white mark on #48A800
✗ Ignores large text: 2 lines cut off with “…”
```

- **It measures** 11 signs: faint text, tiny text, default AI purple, cream pages, too many colours, stock words, emoji as icons,
  no dark mode, ignoring large text, black marks on strong colours in light mode.
- **It looks** like a designer: is the drawing any good, what leads the screen, do corners and spacing agree, do the words say anything.
- **Weak picture?** It writes a ready ChatGPT prompt in your app's own colours and line, then puts the picture in and checks again.

---

## Questions

**Will it change my brand?** No. Colours, layout, words and features stay yours. It makes the smallest change that solves the problem.

**Does it touch my Simulator settings?** `/slop-check` switches dark mode and text size to look, then puts them back. `/smooth` turns Reduce Motion on for one film,
then off again.

**Can I use only the checkers, without AI?** Yes:
```bash
bash skills/slop-check/scripts/slopcheck.sh --src .
bash skills/smooth/scripts/smooth.sh code .
bash skills/smooth/scripts/smooth.sh film --seconds 5
```

**How sure is it?** The measuring is a script, so you can check every number. The looking is an opinion, and it says so.
The Simulator cannot prove 120 Hz on a real phone, and `/smooth` tells you that too.

**What is not in here?** Whole new screens, a big library of real-app references, transitions between screens that share many parts.
That is [**Sapientaste**](https://sapientaste.com): design taste for AI-built mobile apps.

---

If it caught something in your app, a ⭐ helps other people find it. Found a false alarm? Open an issue with a screenshot.

Made by [Harshit](https://x.com/oiharshit) at [Sapientaste](https://sapientaste.com) · MIT
