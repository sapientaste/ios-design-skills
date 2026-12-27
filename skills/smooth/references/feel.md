# How it should feel

## Seven rules
1. **What is on screen before and after the tap stays and moves.** Same face, same card, same button → one view that travels. Never fade the
   old copy out and a new copy in. Nothing shared → a plain 0.18 s fade. Don't invent travel.
2. **Everything starts on the tap.** No part waits for another to land. A part may follow by 30 to 60 ms, never by a timer.
3. **Old words leave fast** (under 0.1 s), new words come in while things still move. Two titles on top of each other is the ugliest frame there is.
4. **Two springs, plus one.** Surfaces (sheet, page, panel) `response 0.35, damping 1`. Objects on them `0.42 / 0.8`. A card that opens and
   everything it pushes: one spring, `0.4 / 0.86`.
5. **Back is the same way back**, into the same place, a bit faster.
6. **Seen often = short and quiet.** Fifty times a day: 0.2 s, almost nothing. Once in a life (first launch, a goal reached): it may take 1 s. One big
   moment on a screen, the rest supports it.
7. **At rest, nothing moves.** No drifting backgrounds, floating blobs, pulsing buttons. Only real work in progress may move by itself.

## Their word → the change
| They say | Usually wrong | Change |
|---|---|---|
| slow, heavy, laggy | over 0.45 s, or waits before it starts | surfaces 0.35 s, start on the tap |
| floaty | ease-in-out, low damping on something big | damping 1 for anything big |
| cheap, bouncy, childish | damping under 0.6 | 0.8 for objects, 1 for surfaces |
| stiff, robotic | linear, or a fixed curve on something a finger moves | a spring that starts with the finger's speed |
| jumpy, glitchy | a view removed and a new one added; layout changed outside the animation | one view, one identity, one `withAnimation` |
| busy, too much | several things ask for attention | keep the one that explains what happened, fade the rest |
| dead, flat | no press answer, no haptic, states switch | press style, then the one moment that matters |

## The numbers
| What moves | Spring (response, damping) | About |
|---|---|---|
| sheet, page, anything big | 0.35, 1 | never bounces |
| a card or button that opens where it is | 0.40, 0.86 | everything it pushes uses the same |
| a small object that lands | 0.42, 0.80 | one small bounce, under 15 % of the way |
| something thrown that comes back | 0.40, 0.65 | only after a real throw |
| press | 0.22, 0.90, to 97 % | on finger down |
| many things changing place | 0.35, 1 | all start together |
| colour, blur, words | ease out 0.18 s | |
| a timer, a hold | linear | it shows real time |
| flight to a basket | 0.55 s on a curve | the number changes when it touches, not when it was tapped |

Most moves are done in 0.27 s (small) to 0.40 s (a full screen). Leaving takes about 60 % of coming, and never bounces. Followers start 30 to 60 ms
apart, 8 at most. Nothing ever grows from size 0: start at 0.9 with a fade. Words come in as one block, and rise 6 pt at most.

## Not in the kit, but common
- **Chat.** Sent: the suggestions leave in 0.08 s, then the bubble comes in at their place. Reply: the typing bubble itself grows into the answer; one
  bubble, never dots fading under words. A haptic only for what they send, not for what arrives.
- **A scroll view that grows at the bottom.** Scrolling to the end after adding a row makes two moves. iOS 18: `.defaultScrollAnchor(.bottom, for: .sizeChanges)`
  and add the row inside `withAnimation`: the list and the row move as one.
- **Text that becomes a field.** One field all the time, the box around it grows. Swapping a Text for a TextField jumps. Check that VoiceOver still reads it as normal text.
- **A choice between big cards.** Fade the outline from one to the other. A travelling outline crosses the words of both.

## Fingers
- **Down:** the thing is under the finger, 1 to 1, with no animation. It must move by at least 8 pt before a drag begins, and then keeps to one direction.
- **Caught in mid-move:** start from where it is on the screen now, not from where it was going.
- **Past the end:** it gives way less and less. Never a wall.
- **Up:** decide from where it would land (place + speed × 0.18), then a spring that starts with the finger's speed. A short flick is enough.
  A finger that rested for 0.09 s has no speed, whatever the event says.
- **A line that switches something** (delete now, next place) needs two lines, one to go in and one to go out, or it flickers.
- One number drives everything that belongs together: the sheet, the dimming, the corner.
- Every gesture has a visible button that does the same, and a VoiceOver action.

## Haptics
| Moment | Feel |
|---|---|
| a choice changes, a place is passed | selection |
| picked up | soft impact |
| lands, snaps | rigid impact, a little weaker |
| done, sent, saved | success |
| wrong | error |
| opening a page, a normal tap, scrolling | nothing |

One per event, at the moment the picture shows it, never when nobody touched anything. Never inside a shared button style: it would buzz twice.

## 120 frames a second
A frame has 8 ms. Cheap to move: place, scale, turn, opacity. Expensive: size, padding, font size, blur, a shadow on something that changes shape.
- Grow things by scaling them, or by changing one outer box while the inside keeps its size.
- Nothing that changes every frame goes into state the whole screen reads. React Native: shared values and worklets, never `setState` in a drag.
- Pictures loaded and haptics ready before the move, not during it. New rows go in after it.
- Off the screen, loops stop.

## Traps we fell into
**SwiftUI**
- A place worked out from the finger or the scroll: `.visualEffect { c, _ in c.offset(…) }`. A plain `.offset` can be animated a second time by something above it.
- `.animation(press, value: down)` on the outside takes over every animation inside: a one-second fill was over in 0.27 s. Keep it to its own change:
  `.animation(Smooth.press) { $0.scaleEffect(…) }`, with the value read inside.
- A `@Binding` copied to `@State` in `onChange` falls behind when it changes twice in a frame. Read it in `body`.
- `.geometryGroup()` on a parent that moves while its children appear, or they fly in from somewhere else.
- `keyframeAnimator` and `phaseAnimator` can't be caught. Never on something a finger can reach.

**React Native**
- The "finished" function you pass through your own helper needs `'worklet';` as its first words. Without it the app closes, with no message.
- All rows report their size in the same moment. Collect the sizes in a ref, then write the shared value once, or they overwrite each other.
- No hook after an early `return null`.

**Both**
- A panel that grows around words that stand still cuts through them. Scale the words with the panel.
- Words that slide over a picture need a solid page behind them.
- Something that flies from near the top must not leave the screen: lower the arc.
- Old picture out while the new one comes in = pale in the middle. Keep the old one whole until it is covered.

## Reduce Motion
No travel, no zoom, no spin, no shake. A 0.18 s fade shows the same change. Test it: Settings → Accessibility → Motion.

## Reading a film strip (`move-1.png`)
Ten frames and under them how much moved. Look for:
- **the hill:** quick up, long soft down = good. A spike alone = a jump. A gap = it stopped. Two hills = two starts.
- **two of the same thing** in one frame: old and new copy cross-fading. Rule 1.
- **words over words.** Rule 3.
- **empty middle:** old gone, new not here yet. Start the new part earlier.
- **the edge:** something cut flat by a box while it moves.
- **the last two frames:** if anything snaps at the end, the layout changed outside the animation.
