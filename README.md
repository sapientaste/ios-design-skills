# Sapientaste App Design Skills

**Your AI wrote the app. These two free skills make it stop looking and moving like it.**

Works in **Claude Code, Codex, Cursor, GitHub Copilot, Gemini CLI, Antigravity, Grok** and any other tool that supports skills.
Free and open source, from [**Sapientaste.com**](https://sapientaste.com).

<a href="https://media.sapientaste.com/site/five-apps-before-after.mp4"><img src="https://media.sapientaste.com/site/five-apps-before-after.webp" alt="Five iPhone apps shown twice: on top as AI makes them on its own, below designed with Sapientaste" width="100%"></a>

*The same five apps. Top: AI on its own. Bottom: designed with [Sapientaste](https://sapientaste.com), our full design plugin. These free skills are the place to start.*
[Watch it in full size](https://media.sapientaste.com/site/five-apps-before-after.mp4)

| Skill | What it does |
|---|---|
| **`slop-check`** | Looks at your real running app and tells you what makes it look AI-made. Then fixes it. |
| **`smooth`** | Gives your app buttery-smooth animation: 24 finished moves, picked for each moment and tried in the Simulator. |

For iPhone apps in **SwiftUI, Expo and React Native**. No account, no key, nothing sent online by the checkers.

## Install both, one line

```bash
npx skills@latest add sapientaste/app-design-skills --skill '*'
```

It asks which tool you use and puts the skills in the right folder. Then open your app in the iOS Simulator and call them:

| Your tool | Type |
|---|---|
| Claude Code, Cursor, Grok | `/slop-check` or `/smooth` |
| Codex | `$slop-check` or `$smooth` |
| Any other tool | "use the slop-check skill on this screen" |

You need a Mac with Xcode. Codex asks before it lets a skill use the Simulator: say yes. Grok reads a project's skills only after you trust the folder.

<details>
<summary>Prefer a Claude Code plugin?</summary>

```
/plugin install app-design-skills --marketplace sapientaste/app-design-skills
```

</details>

---

## `/smooth`: animation that feels like a real iPhone app

Ask an AI for animation and you get a fade and a bounce. Smooth is something else: it starts on the touch, stays under the finger, keeps the
finger's speed when you let go, and can be caught in mid-air.

`/smooth` looks at your screen, picks the right move for each moment and builds it in, in your colours. No packages for SwiftUI (iOS 17+).
React Native and Expo use Reanimated.

**12 big moves**

| | |
|---|---|
| **Sheet** | stops where you say, follows a flick, the list inside takes over at the top |
| **Open** | a tile grows into its page; pull down and it goes back into its place |
| **Swipe** | a bit shows the button, far or fast deletes, the list closes the gap |
| **Slide** | glides on a tap, sticks to the finger, stretches at the end |
| **Reorder** | hold, lift, the others make room |
| **Menu** | the round button becomes the menu |
| **Fly** | the thing lands in the basket, *then* the number changes |
| **Rearrange** | pile, list, grid: every card walks to its new place |
| **Hold** | fills while you hold, runs back when you let go |
| **Stretch** | the picture on top grows when you pull |
| **Photo** | one picture becomes the next without going pale |
| **Carousel** | cards that stop in the middle, a dot that stretches |

**12 small ones:** press · choose · done · count · open in place · arrive · next step · send · error shake · loading · throw a card · undo

Every one has a Reduce Motion version. All of it is source code you own: `SmoothKit` and `SmoothMoves`, for Swift and for React Native.

**Already have animation that feels cheap?** It finds 15 habits in your code, films the move in the Simulator, looks at it frame by frame and
puts the right one in its place.

**Say it in your words:** "add animation to this screen", "make this sheet feel native", "this feels slow", "the list jumps".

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

**Did these two skills make the bottom row in the video?** No. That is [**Sapientaste**](https://sapientaste.com), the paid plugin: it designs whole screens and flows
and makes the choices a designer would make. These free skills check, fix and animate the app you already have.

**It was called iOS Design Skills before?** Yes, same skills, new name. Old links and installs still lead here.

---

If it caught something in your app, a ⭐ helps other people find it. Found a false alarm? Open an issue with a screenshot.

**Want the whole app designed, not only checked? → [Sapientaste.com](https://sapientaste.com)**

Made by [Harshit](https://x.com/oiharshit) at [Sapientaste](https://sapientaste.com) · MIT
