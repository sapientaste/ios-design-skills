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

## Which moment gets what
| Moment | Kit | Notes |
|---|---|---|
| any button | Press | on finger down, not on release |
| tabs, segments, filters | Choose | the pill travels |
| task, habit, order done | Done | tick is drawn; list item stays where it is for a moment |
| a total, a score, a price | Count | cause first: the coin lands, then the number rolls |
| card or row shows more | Open in place | neighbours use the same spring |
| list or results appear | Arrive | first time only, never on every scroll or tab change |
| next question, next step | Swap | the main button stays put, only its words change |
| pay, send, save | Send | never a full-screen spinner |
| wrong field | No | with words next to it: what happened, what to do |
| content on its way | Wait | nothing for 0.3 s, then shapes in the size of the content |
| accept or reject one card | Throw | plus two visible buttons |
| deleted, archived | Undo | 4 s, instead of "Are you sure?" |

Sheets, pushes, menus, pull to refresh, swipe rows: use the system's own. They are already right.

## Not in the kit, but common
- **Chat.** Sent: the suggestions leave in 0.08 s, then the bubble comes in at their place. Reply: the typing bubble itself grows into the answer; one
  bubble, never dots fading under words. A haptic only for what they send, not for what arrives.
- **A scroll view that grows at the bottom.** Scrolling to the end after adding a row makes two moves. iOS 18: `.defaultScrollAnchor(.bottom, for: .sizeChanges)`
  and add the row inside `withAnimation`: the list and the row move as one.
- **Text that becomes a field.** One field all the time, the box around it grows. Swapping a Text for a TextField jumps. Check that VoiceOver still reads it as normal text.
- **A choice between big cards.** Fade the outline from one to the other. A travelling outline crosses the words of both.

## Fingers
- The thing stays under the finger, 1 to 1. Past the end it gives way less and less.
- Letting go: decide from where it would land (place + speed × 0.15), and start the spring with the finger's speed.
- It can be caught again in the middle of moving, with no jump.
- Every gesture has a visible button that does the same.

## Haptics
Something chosen: selection. Something done: success. Something wrong: error. One per event, always with the picture, never on scroll, never when
nobody touched anything.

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
