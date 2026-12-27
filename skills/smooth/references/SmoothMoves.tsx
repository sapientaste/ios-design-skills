// SmoothMoves: 12 bigger moves for React Native and Expo, the ones a finger drives and the ones that carry you between screens.
// Goes next to SmoothKit.tsx (it uses its springs). Needs react-native-reanimated (3 or 4), react-native-gesture-handler, expo-haptics.
// GestureHandlerRootView must be around your app. Free, from Sapientaste (sapientaste.com).
import React, { createContext, useCallback, useContext, useEffect, useMemo, useRef, useState } from 'react';
import { LayoutChangeEvent, Pressable, StyleProp, StyleSheet, Text, View, ViewStyle, useWindowDimensions } from 'react-native';
import Animated, {
  Easing, FadeOut, LinearTransition, ReduceMotion, SharedValue, cancelAnimation, interpolate, runOnJS, useAnimatedReaction, useAnimatedScrollHandler, useAnimatedStyle,
  useDerivedValue, useReducedMotion, useSharedValue, withSpring, withTiming,
} from 'react-native-reanimated';
import { Gesture, GestureDetector } from 'react-native-gesture-handler';
import * as Haptics from 'expo-haptics';
import { smooth } from './SmoothKit';

type Box = { style?: StyleProp<ViewStyle>; children?: React.ReactNode };
type Host = React.ComponentRef<typeof View>;
type Rect = { x: number; y: number; w: number; h: number };
const tick = () => { Haptics.selectionAsync(); };
const landed = () => { Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Rigid); };
const lifted = () => { Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Soft); };

// The things every good drag has. A shared value always knows where the thing is right now, so a catch in mid-move never jumps:
// on finger down do cancelAnimation(v) and start from v.value.

/** Where a thing would come to rest if you let go now. Choose the stop from this, not from where the finger is. */
export function landing(at: number, speed: number) { 'worklet'; return at + speed * 0.18; }
/** Past the end it gives way less and less. Never a wall. */
export function rubber(past: number, size: number): number { 'worklet'; const d = Math.abs(past); return Math.sign(past) * (1 - 1 / ((d * 0.55) / size + 1)) * size; }
/** Finger up: a spring that starts with the speed the finger had. If you pass `done`, start it with 'worklet'; or the app closes. */
export function release(to: number, speed: number, done?: (finished?: boolean) => void) { 'worklet'; return withSpring(to, { ...smooth.surface, velocity: speed }, done); }
/** A finger that rested before it let go has no speed, whatever the event says. */
function useFinger() {
  const when = useSharedValue(0), last = useSharedValue(0);
  return useMemo(() => ({
    moved: (at: number) => { 'worklet'; if (Math.abs(at - last.value) > 1) { last.value = at; when.value = Date.now(); } },
    speed: (v: number) => { 'worklet'; return Date.now() - when.value > 90 ? 0 : v; },
  }), [when, last]);
}
const useLatest = <F extends (...a: any[]) => void>(f: F | undefined) => { const r = useRef(f); r.current = f; return useCallback((...a: Parameters<F>) => r.current?.(...a), []); };

/** 13 · Sheet. Follows the finger, stops at your heights, can be caught on its way. Put a long list in <SmoothSheetList>. */
type SheetTalk = { list: ReturnType<typeof Gesture.Native>; y: SharedValue<number>; tall: boolean };
const SheetContext = createContext<SheetTalk | null>(null);
export function SmoothSheet({ open, onClose, stops = [0.45, 0.9], fill = '#fff', grabber = '#C7C7CC', corner = 32, children }:
  { open: boolean; onClose: () => void; stops?: number[]; fill?: string; grabber?: string; corner?: number; children: React.ReactNode }) {
  const { height: H } = useWindowDimensions(), still = useReducedMotion(), finger = useFinger();
  const tops = useMemo(() => stops.map((s) => s * H), [stops.join(), H]), top = tops[tops.length - 1];
  const [alive, setAlive] = useState(open), [tall, setTall] = useState(false);
  const h = useSharedValue(0), seen = useSharedValue(0), from = useSharedValue(0), skip = useSharedValue(0), mine = useSharedValue(false), y = useSharedValue(0);
  const close = useLatest(onClose), gone = useCallback(() => setAlive(false), []);
  useEffect(() => {
    if (open) { setAlive(true); setTall(tops.length === 1); seen.value = withTiming(1, smooth.fade); h.value = withSpring(tops[0], smooth.surface); }
    else if (alive) { seen.value = withTiming(0, smooth.fade, (ok) => { if (ok && still) runOnJS(gone)(); }); if (!still) h.value = withSpring(0, smooth.surface, (ok) => { if (ok) runOnJS(gone)(); }); }
  }, [open]);
  const list = useMemo(() => Gesture.Native(), []);
  const pan = Gesture.Pan().activeOffsetY([-8, 8]).failOffsetX([-16, 16]).simultaneousWithExternalGesture(list)
    .onStart(() => { cancelAnimation(h); from.value = h.value; skip.value = 0; mine.value = false; })
    .onUpdate((e) => {
      finger.moved(e.translationY);
      if (tall && !mine.value && (y.value > 0 || e.translationY < 0)) { skip.value = e.translationY; return; }     // the list is scrolling, the sheet waits
      mine.value = true;
      const want = from.value - (e.translationY - skip.value);
      h.value = want > top ? top + (tall ? 0 : rubber(want - top, 160)) : Math.max(0, want);
    })
    .onEnd((e) => {
      if (!mine.value) return;
      const v = finger.speed(e.velocityY), land = landing(h.value, -v);
      if (land < tops[0] * 0.5) { runOnJS(close)(); h.value = release(0, -v, (ok) => { 'worklet'; if (ok) runOnJS(gone)(); }); return; }
      let i = 0; tops.forEach((t, k) => { if (Math.abs(t - land) < Math.abs(tops[i] - land)) i = k; });
      h.value = release(tops[i], -v); runOnJS(setTall)(i === tops.length - 1); if (Math.abs(tops[i] - from.value) > 2) runOnJS(tick)();
    });
  const sheet = useAnimatedStyle(() => ({ opacity: still ? seen.value : 1, transform: [{ translateY: H - h.value }] }));
  const dim = useAnimatedStyle(() => ({ opacity: 0.2 * (still ? seen.value : Math.min(1, h.value / tops[0])) }));
  const talk = useMemo(() => ({ list, y, tall }), [list, y, tall]);
  if (!alive) return null;
  return (
    <View style={StyleSheet.absoluteFill} pointerEvents="box-none">
      <Animated.View style={[StyleSheet.absoluteFill, { backgroundColor: '#000' }, dim]} pointerEvents={open ? 'auto' : 'none'}><Pressable style={{ flex: 1 }} accessibilityLabel="Close" onPress={onClose} /></Animated.View>
      <GestureDetector gesture={pan}>
        <Animated.View accessibilityViewIsModal onAccessibilityEscape={onClose} style={[{ position: 'absolute', left: 0, right: 0, top: 0, height: top + 200, paddingBottom: 200, backgroundColor: fill, borderTopLeftRadius: corner, borderTopRightRadius: corner }, sheet]}>
          <View style={{ width: 36, height: 5, borderRadius: 3, backgroundColor: grabber, alignSelf: 'center', marginVertical: 8 }} />
          <SheetContext.Provider value={talk}>{children}</SheetContext.Provider>
        </Animated.View>
      </GestureDetector>
    </View>
  );
}
/** The list inside a sheet: it scrolls once the sheet is at its tallest, and hands the finger back at its top. */
export function SmoothSheetList({ style, children }: Box) {
  const talk = useContext(SheetContext)!;
  const y = talk.y, onScroll = useAnimatedScrollHandler((e) => { y.value = e.contentOffset.y; });
  return <GestureDetector gesture={talk.list}><Animated.ScrollView style={[{ flex: 1 }, style]} scrollEnabled={talk.tall} bounces={false} scrollEventThrottle={1} onScroll={onScroll}>{children}</Animated.ScrollView></GestureDetector>;
}

// Where things are, so something can fly to them or grow out of them. Measured only when needed.
type Spots = { refs: Map<string, Host>; hidden: string | null };
const SpotContext = createContext<Spots>({ refs: new Map(), hidden: null });
const whereIs = (v?: Host | null) => new Promise<Rect | null>((ok) => (v ? v.measureInWindow((x, y, w, h) => ok(w ? { x, y, w, h } : null)) : ok(null)));
/** Give a tile, a basket or a counter a name, so that Open and Fly can find it. */
export function SmoothSpot({ id, style, children }: Box & { id: string }) {
  const { refs, hidden } = useContext(SpotContext);
  return <View collapsable={false} ref={(v) => { if (v) refs.set(id, v); else refs.delete(id); }} style={[style, hidden === id && { opacity: 0 }]}>{children}</View>;
}

/** 14 · Open. The tile itself grows into the page and goes back into its place. Pull the page down to put it back.
 *  pageCorner: the corner of the phone's own screen; 0 on phones with square corners.
 *  The page is scaled as a whole. Something in the cover with a fixed size (an icon, a word) must keep it: scale it by 1 / scale.value, the third thing page gets.
 *  <SmoothOpen home={(open) => tiles in <SmoothSpot id>, onPress={() => open(id)}} page={(id, close, scale) => the same cover on top, words below} /> */
export function SmoothOpen({ home, page, corner = 20, pageCorner = 44, fill = '#fff' }:
  { home: (open: (id: string) => void) => React.ReactNode; page: (id: string, close: () => void, scale: SharedValue<number>) => React.ReactNode; corner?: number; pageCorner?: number; fill?: string }) {
  const still = useReducedMotion(), finger = useFinger(), host = useRef<Host>(null), refs = useRef(new Map<string, Host>()).current;
  const [size, setSize] = useState({ w: 1, h: 1 }), [shown, setShown] = useState<{ id: string; at: Rect } | null>(null), [open, setOpen] = useState(false);
  const p = useSharedValue(0), x = useSharedValue(0), y = useSharedValue(0), fx = useSharedValue(0), fy = useSharedValue(0);
  const go = useCallback(async (id: string) => {
    const [a, o] = await Promise.all([whereIs(refs.get(id)), whereIs(host.current)]);
    x.value = 0; y.value = 0; p.value = 0;
    setShown({ id, at: a && o ? { x: a.x - o.x, y: a.y - o.y, w: a.w, h: a.h } : { x: 0, y: 0, w: size.w, h: size.h } }); setOpen(true);
  }, [refs, size, p, x, y]);
  useEffect(() => { if (shown) p.value = still ? withTiming(1, smooth.fade) : withSpring(1, smooth.surface); }, [shown?.id]);
  const gone = useCallback(() => setShown(null), []), shut = useCallback(() => setOpen(false), []);
  const leave = (speed: number) => {
    'worklet';
    runOnJS(shut)();
    const done = (ok?: boolean) => { 'worklet'; if (ok) runOnJS(gone)(); };
    p.value = still ? withTiming(0, smooth.fade, done) : withSpring(0, smooth.surface, done);
    x.value = withSpring(0, smooth.surface); y.value = release(0, speed);
  };
  const back = useSharedValue(1);
  const pan = Gesture.Pan().activeOffsetY(12).failOffsetX([-24, 24])
    .onStart(() => { cancelAnimation(p); cancelAnimation(x); cancelAnimation(y); back.value = p.value; fx.value = x.value; fy.value = y.value; })
    .onUpdate((e) => { finger.moved(e.translationY); const to = fy.value + e.translationY; x.value = fx.value + e.translationX; y.value = to > 0 ? to : rubber(to, 80); })
    .onEnd((e) => {
      const v = finger.speed(e.velocityY);
      if (landing(y.value, v) > 140 && v > -100) leave(v);
      else { x.value = withSpring(0, smooth.surface); y.value = release(0, v); p.value = withSpring(1, smooth.surface); runOnJS(setOpen)(true); }
    });
  const at = shown?.at ?? { x: 0, y: 0, w: size.w, h: size.h };
  const scale = useDerivedValue(() => (still ? 1 : Math.max(0.01, ((at.w + (size.w - at.w) * p.value) * (1 - Math.min(0.18, Math.max(0, y.value) / 2200))) / size.w)));
  const grow = useAnimatedStyle(() => {
    if (still) return { opacity: p.value, height: size.h, borderRadius: pageCorner, transform: [{ translateX: x.value }, { translateY: y.value }, { scale: 1 }] };
    const away = 1 - Math.min(0.18, Math.max(0, y.value) / 2200), s = ((at.w + (size.w - at.w) * p.value) * away) / size.w, tall = (at.h / at.w) * size.w;
    return {
      opacity: 1, height: tall + (size.h - tall) * p.value, borderRadius: (corner + (pageCorner - corner) * p.value) / Math.max(s, 0.01),      // one box changes height, the page inside never lays out again
      transform: [{ translateX: at.x * (1 - p.value) + ((size.w * (1 - away)) / 2) * p.value + x.value }, { translateY: at.y * (1 - p.value) + y.value }, { scale: s }],
    };
  });
  const dim = useAnimatedStyle(() => ({ opacity: 0.2 * p.value }));
  const spots = useMemo(() => ({ refs, hidden: still ? null : shown?.id ?? null }), [refs, shown, still]);
  return (
    <View ref={host} collapsable={false} style={{ flex: 1 }} onLayout={(e: LayoutChangeEvent) => { const { width: w, height: h } = e.nativeEvent.layout; setSize({ w, h }); }}>
      <View style={{ flex: 1 }} accessibilityElementsHidden={open} importantForAccessibility={open ? 'no-hide-descendants' : 'auto'}><SpotContext.Provider value={spots}>{home(go)}</SpotContext.Provider></View>
      {shown ? (
        <View style={StyleSheet.absoluteFill} pointerEvents={open ? 'auto' : 'box-none'}>
          <Animated.View style={[StyleSheet.absoluteFill, { backgroundColor: '#000' }, dim]} pointerEvents="none" />
          <GestureDetector gesture={pan}>
            <Animated.View accessibilityViewIsModal onAccessibilityEscape={() => leave(0)} style={[{ position: 'absolute', left: 0, top: 0, width: size.w, overflow: 'hidden', borderCurve: 'continuous', backgroundColor: fill, transformOrigin: 'top left' }, grow]}>
              <View style={{ width: size.w, height: size.h }}>{page(shown.id, () => leave(0), scale)}</View>
            </Animated.View>
          </GestureDetector>
        </View>
      ) : null}
    </View>
  );
}

/** Give it to the rows of a list: <Animated.View layout={SmoothGap}>. When one leaves, the rest close the gap. */
export const SmoothGap = LinearTransition.springify().mass(1).stiffness(322).damping(36);

/** 15 · Swipe. A bit: the button shows. Far or fast: done. Take the row out in onDone; give the list items layout={SmoothGap} so the gap closes.
 *  A button inside the row can send it away the same way: <SmoothSwipe …>{(away) => <Row onDelete={away} />}</SmoothSwipe> */
export function SmoothSwipe({ title, icon, onDone, tint = '#E5383B', corner = 16, style, children }: { style?: StyleProp<ViewStyle>; children?: React.ReactNode | ((away: () => void) => React.ReactNode); title: string; icon: React.ReactNode; onDone: () => void; tint?: string; corner?: number }) {
  const rest = 80, still = useReducedMotion(), finger = useFinger(), done = useLatest(onDone);
  const x = useSharedValue(0), from = useSharedValue(0), w = useSharedValue(360), far = useSharedValue(false), seen = useSharedValue(1), big = useSharedValue(0);
  const go = (speed: number) => {
    'worklet';
    const end = (ok?: boolean) => { 'worklet'; if (ok) runOnJS(done)(); };
    if (still) { seen.value = withTiming(0, smooth.fade, end); return; }
    x.value = withTiming(-w.value, { duration: Math.min(220, Math.max(120, ((w.value + x.value) / Math.max(900, Math.abs(speed))) * 1000)), easing: Easing.out(Easing.quad) }, end);
  };
  const pan = Gesture.Pan().activeOffsetX([-10, 10]).failOffsetY([-10, 10])
    .onStart(() => { cancelAnimation(x); from.value = x.value; })
    .onUpdate((e) => {
      finger.moved(e.translationX);
      const want = from.value + e.translationX; x.value = want > 0 ? rubber(want, 40) : want;
      const now = want < -w.value * 0.42 ? true : want > -w.value * 0.36 ? false : far.value;                     // two lines, so it can't flicker between them
      if (now !== far.value) { far.value = now; big.value = withSpring(now ? 1 : 0, smooth.press); if (now) runOnJS(tick)(); }
    })
    .onEnd((e) => {
      const v = finger.speed(e.velocityX), land = landing(x.value, v);
      if ((far.value && v < 300) || (land < -w.value * 0.6 && x.value < -rest / 2)) go(v);
      else { far.value = false; big.value = withSpring(0, smooth.press); x.value = release(land < -rest / 2 ? -rest : 0, v); }
    });
  const row = useAnimatedStyle(() => ({ transform: [{ translateX: x.value }] }));
  const under = useAnimatedStyle(() => ({ opacity: x.value < -0.5 ? 1 : 0 }));
  const mark = useAnimatedStyle(() => ({ transform: [{ scale: Math.min(1, 0.6 + (-x.value / rest) * 0.4) + 0.2 * big.value }] }));
  const all = useAnimatedStyle(() => ({ opacity: seen.value }));
  return (
    <Animated.View exiting={FadeOut.duration(160).reduceMotion(ReduceMotion.Never)} style={[style, all]} onLayout={(e) => { w.value = e.nativeEvent.layout.width; }} accessible accessibilityActions={[{ name: 'delete', label: title }]} onAccessibilityAction={() => done()}>
      <Animated.View style={[StyleSheet.absoluteFill, { backgroundColor: tint, borderRadius: corner, borderCurve: 'continuous', alignItems: 'flex-end' }, under]}>
        <Pressable accessibilityLabel={title} onPress={() => go(0)} style={{ width: rest, flex: 1, alignItems: 'center', justifyContent: 'center' }}><Animated.View style={mark}>{icon}</Animated.View></Pressable>
      </Animated.View>
      <GestureDetector gesture={pan}><Animated.View style={row}>{typeof children === 'function' ? children(() => go(0)) : children}</Animated.View></GestureDetector>
    </Animated.View>
  );
}

/** 16 · Slide. Tap: it glides there. Drag: under the finger. Past the end: the track stretches a little. */
export function SmoothSlider({ value, onChange, min = 0, max = 1, step, tint = '#0A84FF', track = '#E5E5EA', knob = '#fff', label = 'Value' }:
  { value: number; onChange: (v: number) => void; min?: number; max?: number; step?: number; tint?: string; track?: string; knob?: string; label?: string }) {
  const ball = 28, [way, setWay] = useState(0), finger = useSharedValue(false), down = useSharedValue(0), x = useSharedValue(0), over = useSharedValue(0), from = useSharedValue(0), told = useSharedValue(value);
  const change = useLatest(onChange);
  const place = (v: number) => { 'worklet'; return (way * (v - min)) / (max - min); };
  const read = (at: number) => { 'worklet'; const v = min + (at / Math.max(way, 1)) * (max - min); return step ? Math.min(max, min + Math.round((v - min) / step) * step) : v; };
  const tell = (v: number) => { 'worklet'; if (v !== told.value) { told.value = v; runOnJS(change)(v); if (step) runOnJS(tick)(); } };
  const ready = useRef(false);
  useEffect(() => { if (!way || finger.value || value === told.value && ready.current) return; told.value = value; x.value = ready.current ? withSpring(place(value), smooth.surface) : place(value); ready.current = true; }, [value, way]);
  const pan = Gesture.Pan().minDistance(0).shouldCancelWhenOutside(false).activeOffsetX([-4, 4]).failOffsetY([-14, 14])
    .onStart((e) => { finger.value = true; cancelAnimation(x); const start = e.x - e.translationX - ball / 2; from.value = Math.abs(start - x.value) < 30 ? x.value : start; down.value = withSpring(1, smooth.press); })
    .onUpdate((e) => { const want = from.value + e.translationX, inside = Math.min(way, Math.max(0, want)); x.value = inside; over.value = rubber(want - inside, 24); tell(read(inside)); })
    .onFinalize(() => { if (!finger.value) return; finger.value = false; down.value = withSpring(0, smooth.press); over.value = withSpring(0, smooth.surface); x.value = withSpring(place(read(x.value)), smooth.surface); });
  const tap = Gesture.Tap().maxDuration(400).onEnd((e) => { const v = read(Math.min(way, Math.max(0, e.x - ball / 2))); x.value = withSpring(place(v), smooth.surface); tell(v); });
  const bar = useAnimatedStyle(() => ({ transformOrigin: over.value < 0 ? 'right' : 'left', transform: [{ scaleX: 1 + Math.abs(over.value) / (way + ball) }, { scaleY: 1 + 0.5 * down.value }] }));
  const fill = useAnimatedStyle(() => ({ transform: [{ translateX: x.value - way - ball / 2 }] }));                    // the fill slides, it is never resized
  const dot = useAnimatedStyle(() => ({ transform: [{ translateX: x.value + over.value }, { scale: 1 + 0.12 * down.value }] }));
  const nudge = (by: number) => { const v = Math.min(max, Math.max(min, value + by * (step ?? (max - min) / 10))); onChange(v); };
  return (
    <GestureDetector gesture={Gesture.Exclusive(pan, tap)}>
      <View style={{ height: 44, justifyContent: 'center' }} onLayout={(e) => setWay(e.nativeEvent.layout.width - ball)} accessible accessibilityRole="adjustable" accessibilityLabel={label}
        accessibilityValue={{ min, max, now: value }} accessibilityActions={[{ name: 'increment' }, { name: 'decrement' }]} onAccessibilityAction={(e) => nudge(e.nativeEvent.actionName === 'increment' ? 1 : -1)}>
        <Animated.View style={[{ height: 8, borderRadius: 4, overflow: 'hidden', backgroundColor: track }, bar]}><Animated.View style={[{ width: way + ball, height: 8, backgroundColor: tint }, fill]} /></Animated.View>
        <Animated.View style={[s.ball, { backgroundColor: knob }, dot]} />
      </View>
    </GestureDetector>
  );
}

/** 17 · Reorder. Hold a row: it lifts. Drag: the others make room. Let go: it lands in the gap. For short lists that fit on the screen. */
export function SmoothReorder<T extends { id: string }>({ items, onChange, gap = 10, row }: { items: T[]; onChange: (items: T[]) => void; gap?: number; row: (item: T) => React.ReactNode }) {
  const set = items.map((i) => i.id).sort().join('|');
  return <Rows key={set} items={items} onChange={onChange} gap={gap} row={row} />;
}
// The rows are laid out once, in the order they came. After that only their offsets change, so dropping never flashes.
function Rows<T extends { id: string }>({ items, onChange, gap, row }: { items: T[]; onChange: (items: T[]) => void; gap: number; row: (item: T) => React.ReactNode }) {
  const [born] = useState(() => items.map((i) => i.id)), latest = useRef(items); latest.current = items;
  const order = useSharedValue(items.map((i) => i.id)), sizes = useSharedValue<Record<string, number>>({}), held = useSharedValue<string | null>(null);
  const now = items.map((i) => i.id).join('|');
  useEffect(() => { order.value = latest.current.map((i) => i.id); }, [now, order]);
  const heights = useRef<Record<string, number>>({}), sized = useCallback((id: string, h: number) => { heights.current[id] = h; sizes.value = { ...heights.current }; }, [sizes]);     // all rows report at once: collect them here first, or they overwrite each other
  const change = useLatest(onChange);
  const drop = useCallback((ids: string[]) => { landed(); change(ids.map((id) => latest.current.find((i) => i.id === id)!)); }, [change]);
  const step = (id: string, by: number) => { const a = latest.current.slice(), i = a.findIndex((v) => v.id === id), j = i + by; if (j < 0 || j >= a.length) return; [a[i], a[j]] = [a[j], a[i]]; onChange(a); };
  return (
    <View style={{ gap }}>
      {born.map((id) => { const item = items.find((i) => i.id === id)!; return <Row key={id} id={id} born={born} gap={gap} order={order} sizes={sizes} held={held} sized={sized} drop={drop} step={step}>{row(item)}</Row>; })}
    </View>
  );
}
function Row({ id, born, gap, order, sizes, held, sized, drop, step, children }: { id: string; born: string[]; gap: number; order: SharedValue<string[]>; sizes: SharedValue<Record<string, number>>; held: SharedValue<string | null>;
  sized: (id: string, h: number) => void; drop: (ids: string[]) => void; step: (id: string, by: number) => void; children: React.ReactNode }) {
  const top = (list: string[], who: string) => { 'worklet'; let t = 0; for (const k of list) { if (k === who) break; t += (sizes.value[k] ?? 0) + gap; } return t; };
  const still = useReducedMotion(), y = useSharedValue(0), from = useSharedValue(0), up = useSharedValue(0), front = useSharedValue(0);
  useAnimatedReaction(() => top(order.value, id) - top(born, id), (to, was) => { if (held.value !== id && was !== null && to !== was) y.value = withSpring(to, smooth.surface); });
  const pan = Gesture.Pan().activateAfterLongPress(300)
    .onStart(() => { held.value = id; front.value = 2; cancelAnimation(y); from.value = y.value; up.value = withSpring(1, smooth.press); runOnJS(lifted)(); })
    .onUpdate((e) => {
      y.value = from.value + e.translationY;
      const mine = top(born, id) + y.value, h = sizes.value[id] ?? 0, list = order.value, i = list.indexOf(id); let to = i;       // a neighbour moves when half of it is covered
      while (to < list.length - 1) { const k = list[to + 1], kh = sizes.value[k] ?? 0; if (mine + h > top(list, k) + kh / 2) to++; else break; }
      while (to > 0 && to <= i) { const k = list[to - 1], kh = sizes.value[k] ?? 0; if (mine < top(list, k) + kh / 2) to--; else break; }
      if (to !== i) { const n = list.slice(); n.splice(i, 1); n.splice(to, 0, id); order.value = n; runOnJS(tick)(); }
    })
    .onFinalize(() => {
      if (held.value !== id) return;
      held.value = null; front.value = 1; up.value = withSpring(0, smooth.surface);
      y.value = withSpring(top(order.value, id) - top(born, id), smooth.surface, (ok) => { if (ok) front.value = 0; });
      runOnJS(drop)(order.value);
    });
  const look = useAnimatedStyle(() => ({ zIndex: front.value, transform: [{ translateY: y.value }, { scale: still ? 1 : 1 + 0.03 * up.value }], shadowOpacity: 0.16 * up.value }));
  return (
    <GestureDetector gesture={pan}>
      <Animated.View style={[s.lift, look]} onLayout={(e) => sized(id, e.nativeEvent.layout.height)} accessible
        accessibilityActions={[{ name: 'up', label: 'Move up' }, { name: 'down', label: 'Move down' }]} onAccessibilityAction={(e) => step(id, e.nativeEvent.actionName === 'up' ? -1 : 1)}>{children}</Animated.View>
    </GestureDetector>
  );
}

/** 18 · Menu. The button becomes the menu, and the menu becomes the button again. Put it in the corner: style={{ position: 'absolute', right: 20, bottom: 40 }} */
export function SmoothMenu({ open, onToggle, width = 250, size = 56, fill = '#111', mark = '#fff', style, children }: Box & { open: boolean; onToggle: (open: boolean) => void; width?: number; size?: number; fill?: string; mark?: string }) {
  const still = useReducedMotion(), p = useSharedValue(open ? 1 : 0), words = useSharedValue(open ? 1 : 0), [tall, setTall] = useState(0);
  useEffect(() => { p.value = withSpring(open ? 1 : 0, smooth.open); words.value = withTiming(open ? 1 : 0, { duration: open ? 260 : 80, easing: open ? Easing.in(Easing.quad) : Easing.out(Easing.quad), reduceMotion: ReduceMotion.Never }); }, [open, p, words]);
  const box = useAnimatedStyle(() => ({ width: size + (width - size) * p.value, height: size + tall * p.value, borderRadius: size / 2 - 2 * p.value }));
  const rows = useAnimatedStyle(() => ({ opacity: words.value, transform: [{ scale: still ? 1 : (size + (width - size) * p.value) / width }] }));   // the rows grow with the panel, so its edge never cuts a word
  const cross = useAnimatedStyle(() => ({ transform: [{ rotate: `${45 * p.value}deg` }] }));
  return (
    <Animated.View style={[s.menu, { backgroundColor: fill }, style, box]}>
      <View style={[StyleSheet.absoluteFill, { overflow: 'hidden', borderRadius: size / 2 - 2, borderCurve: 'continuous' }]} pointerEvents={open ? 'auto' : 'none'} accessibilityElementsHidden={!open} importantForAccessibility={open ? 'auto' : 'no-hide-descendants'}>
        <Animated.View onLayout={(e) => setTall(e.nativeEvent.layout.height)} style={[{ position: 'absolute', right: 0, bottom: size, width, transformOrigin: `${width}px ${tall + size}px` }, rows]}>{children}</Animated.View>
      </View>
      <Pressable accessibilityRole="button" accessibilityLabel={open ? 'Close' : 'Add'} accessibilityState={{ expanded: open }} onPress={() => onToggle(!open)} style={{ position: 'absolute', right: 0, bottom: 0, width: size, height: size, alignItems: 'center', justifyContent: 'center' }}>
        <Animated.View style={[{ width: 20, height: 20 }, cross]}><View style={[s.line, { backgroundColor: mark }]} /><View style={[s.line, { backgroundColor: mark, transform: [{ rotate: '90deg' }] }]} /></Animated.View>
      </Pressable>
    </Animated.View>
  );
}

/** 19 · Fly. The thing you added travels on a curve to where it now lives. THEN the number changes.
 *  <SmoothFlights>screen with <SmoothSpot id="a"> and <SmoothSpot id="basket"></SmoothFlights>   const fly = useSmoothFly();   fly('a', 'basket', <Thumb />, () => setCount(c => c + 1)) */
type Fly = (what: string, to: string, thing: React.ReactNode, onLanded: () => void) => void;
const FlyContext = createContext<Fly>((_, __, ___, done) => done());
export const useSmoothFly = () => useContext(FlyContext);
export function SmoothFlights({ children }: { children: React.ReactNode }) {
  const still = useReducedMotion(), host = useRef<Host>(null), spots = useRef<Spots>({ refs: new Map(), hidden: null }).current, next = useRef(0);
  const [flights, setFlights] = useState<{ key: number; from: Rect; to: Rect; thing: React.ReactNode; done: () => void }[]>([]);
  const fly = useCallback<Fly>(async (what, to, thing, done) => {
    if (still) return done();
    const [a, b, o] = await Promise.all([whereIs(spots.refs.get(what)), whereIs(spots.refs.get(to)), whereIs(host.current)]);
    if (!a || !b || !o) return done();
    const key = next.current++;
    setFlights((f) => [...f, { key, thing, done, from: { ...a, x: a.x - o.x, y: a.y - o.y }, to: { ...b, x: b.x - o.x, y: b.y - o.y } }]);
  }, [still, spots]);
  const gone = useCallback((key: number) => setFlights((f) => f.filter((v) => v.key !== key)), []);
  return (
    <View ref={host} collapsable={false} style={{ flex: 1 }}>
      <SpotContext.Provider value={spots}><FlyContext.Provider value={fly}>{children}</FlyContext.Provider></SpotContext.Provider>
      <View style={StyleSheet.absoluteFill} pointerEvents="none" accessibilityElementsHidden importantForAccessibility="no-hide-descendants">{flights.map(({ key, ...f }) => <Flying key={key} {...f} gone={() => gone(key)} />)}</View>
    </View>
  );
}
function Flying({ from: a, to: b, thing, done, gone }: { from: Rect; to: Rect; thing: React.ReactNode; done: () => void; gone: () => void }) {
  const t = useSharedValue(0), bye = useLatest(gone);
  useEffect(() => {
    t.value = withTiming(1, { duration: 550, easing: Easing.bezier(0.4, 0, 0.3, 1) }, (ok) => { if (ok) runOnJS(bye)(); });
    const touch = setTimeout(done, 400); return () => clearTimeout(touch);                                               // it touches here, the last frames only settle
  }, []);
  const dx = b.x + b.w / 2 - a.x - a.w / 2, dy = b.y + b.h / 2 - a.y - a.h / 2, lift = Math.min(120, 40 + Math.hypot(dx, dy) * 0.18, Math.max(16, a.y + dy / 2 - 50)), end = Math.max(0.2, Math.min(1, Math.max(b.w, 24) / a.w));
  const look = useAnimatedStyle(() => { const k = t.value, arc = 4 * k * (1 - k); return { opacity: k > 0.9 ? (1 - k) * 10 : 1, transform: [{ translateX: a.x + dx * k }, { translateY: a.y + dy * k - lift * arc }, { scale: 1 + (end - 1) * k + 0.08 * arc }] }; });
  return <Animated.View style={[{ position: 'absolute', left: 0, top: 0, width: a.w, height: a.h }, look]}>{thing}</Animated.View>;
}

/** 20 · Rearrange. The same cards as a pile, a list or a grid. Nothing is replaced, every card walks to its new place. Up to about 12 cards. */
export function SmoothArrange({ shape, gap = 12, tall = { pile: 300, list: 84, grid: 150 }, style, children }: Box & { shape: 'pile' | 'list' | 'grid'; gap?: number; tall?: { pile: number; list: number; grid: number } }) {
  const [w, setW] = useState(0), cards = React.Children.toArray(children), n = cards.length, h = tall[shape];
  const at = (i: number): Rect & { s: number } => shape === 'pile' ? { x: 0, y: (Math.min(2, n - 1) - Math.min(i, 2)) * 14, w, h, s: 1 - Math.min(i, 2) * 0.08 }
    : shape === 'list' ? { x: 0, y: i * (h + gap), w, h, s: 1 } : { x: (i % 2) * ((w + gap) / 2), y: Math.floor(i / 2) * (h + gap), w: (w - gap) / 2, h, s: 1 };
  const full = shape === 'pile' ? h + 28 : shape === 'list' ? n * (h + gap) - gap : Math.ceil(n / 2) * (h + gap) - gap;
  return <View style={[{ height: full }, style]} onLayout={(e) => setW(e.nativeEvent.layout.width)}>{w ? cards.map((c, i) => <Card key={(c as React.ReactElement).key ?? i} z={n - i} {...at(i)}>{c}</Card>) : null}</View>;
}
function Card({ x, y, w, h, s: k, z, children }: Rect & { s: number; z: number; children: React.ReactNode }) {
  const at = useSharedValue({ x, y, w, h, k }), first = useRef(true);
  useEffect(() => { if (first.current) { first.current = false; return; } at.value = withSpring({ x, y, w, h, k }, smooth.surface); }, [x, y, w, h, k, at]);
  const look = useAnimatedStyle(() => ({ width: at.value.w, height: at.value.h, transform: [{ translateX: at.value.x }, { translateY: at.value.y }, { scale: at.value.k }] }));
  return <Animated.View style={[{ position: 'absolute', left: 0, top: 0, zIndex: z, transformOrigin: 'top' }, look]}>{children}</Animated.View>;
}

/** 21 · Hold. For things you can't take back: it fills while the finger is down, and runs back fast when you let go. */
export function SmoothHold({ title, onDone, seconds = 1, tint = '#E5383B', soft = '#FCE4E4', mark = '#fff', style }: { title: string; onDone: () => void; seconds?: number; tint?: string; soft?: string; mark?: string; style?: StyleProp<ViewStyle> }) {
  const p = useSharedValue(0), down = useSharedValue(0), w = useSharedValue(400), done = useLatest(onDone);
  const yes = useCallback(() => { Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success); done(); }, [done]);
  const back = { duration: 200, easing: Easing.out(Easing.quad), reduceMotion: ReduceMotion.Never };
  const button = useAnimatedStyle(() => ({ transform: [{ scale: 1 - 0.03 * down.value }] }));
  const red = useAnimatedStyle(() => ({ transform: [{ translateX: (p.value - 1) * w.value }] }));
  const words = useAnimatedStyle(() => ({ transform: [{ translateX: (1 - p.value) * w.value }] }));                 // moves against the fill, so the words change colour exactly at the edge
  return (
    <Animated.View style={[style, button]}>
      <Pressable accessibilityRole="button" accessibilityLabel={title} accessibilityActions={[{ name: 'activate' }]} onAccessibilityAction={yes} onLayout={(e) => { w.value = e.nativeEvent.layout.width; }}
        style={{ height: 54, borderRadius: 27, overflow: 'hidden', backgroundColor: soft, justifyContent: 'center' }}
        onPressIn={() => { down.value = withSpring(1, smooth.press); p.value = withTiming(1, { duration: seconds * 1000 * (1 - p.value), easing: Easing.linear, reduceMotion: ReduceMotion.Never }, (ok) => { if (ok) { runOnJS(yes)(); p.value = withTiming(0, back); } }); }}
        onPressOut={() => { down.value = withSpring(0, smooth.press); p.value = withTiming(0, back); }}>
        <Text style={[s.holdWord, { color: tint }]}>{title}</Text>
        <Animated.View style={[StyleSheet.absoluteFill, { backgroundColor: tint, overflow: 'hidden', justifyContent: 'center' }, red]} pointerEvents="none"><Animated.Text style={[s.holdWord, { color: mark }, words]}>{title}</Animated.Text></Animated.View>
      </Pressable>
    </Animated.View>
  );
}

/** 22 · Stretch. The picture on top grows when you pull and falls behind when you scroll. It follows the scroll, never a clock. */
export function SmoothStretch({ picture, height = 320, fill = '#fff', children }: { picture: React.ReactNode; height?: number; fill?: string; children: React.ReactNode }) {
  const still = useReducedMotion(), y = useSharedValue(0), onScroll = useAnimatedScrollHandler((e) => { y.value = e.contentOffset.y; });
  const look = useAnimatedStyle(() => ({ transform: y.value < 0 ? [{ translateY: y.value }, { scale: 1 - y.value / height }] : [{ translateY: still ? 0 : y.value * 0.4 }, { scale: 1 }] }));
  return (
    <Animated.ScrollView onScroll={onScroll} scrollEventThrottle={1}>
      <Animated.View style={[{ height, transformOrigin: 'top' }, look]}>{picture}</Animated.View>
      <View style={{ backgroundColor: fill }}>{children}</View>
    </Animated.ScrollView>
  );
}

/** 23 · Photo. One picture becomes the next without going pale in the middle: the old one stays whole until the new one covers it. */
export function SmoothPhoto({ id, style, children }: Box & { id: string | number }) {
  const [layers, setLayers] = useState([{ id, node: children }]);
  useEffect(() => { setLayers((l) => (l[l.length - 1].id === id ? [...l.slice(0, -1), { id, node: children }] : [...l.filter((v) => v.id !== id).slice(-2), { id, node: children }])); }, [id, children]);
  const only = useCallback((k: string | number) => setLayers((l) => { const i = l.findIndex((v) => v.id === k); return i > 0 ? l.slice(i) : l; }), []);
  return <View style={style}>{layers.map((l, i) => <Layer key={l.id} first={i === 0} covered={() => only(l.id)}>{l.node}</Layer>)}</View>;
}
function Layer({ first, covered, children }: { first: boolean; covered: () => void; children: React.ReactNode }) {
  const o = useSharedValue(first ? 1 : 0), done = useLatest(covered);
  useEffect(() => { o.value = withTiming(1, { duration: 300, easing: Easing.linear, reduceMotion: ReduceMotion.Never }, (ok) => { if (ok) runOnJS(done)(); }); }, []);
  return <Animated.View style={[StyleSheet.absoluteFill, useAnimatedStyle(() => ({ opacity: o.value }))]}>{children}</Animated.View>;
}

/** 24 · Carousel. Cards that stop in the middle; the next one waits a little smaller; the dot stretches with the finger. */
export function SmoothCarousel({ side = 32, gap = 12, tint = '#111', onPage, children }: { side?: number; gap?: number; tint?: string; onPage?: (i: number) => void; children: React.ReactNode }) {
  const { width } = useWindowDimensions(), cards = React.Children.toArray(children), w = width - side * 2, step = w + gap, still = useReducedMotion(), x = useSharedValue(0), page = useLatest(onPage);
  const at = useDerivedValue(() => x.value / step), now = useCallback((i: number) => { tick(); page(i); }, [page]);
  useAnimatedReaction(() => Math.min(cards.length - 1, Math.max(0, Math.round(at.value))), (i, was) => { if (was !== null && i !== was) runOnJS(now)(i); });
  const onScroll = useAnimatedScrollHandler((e) => { x.value = e.contentOffset.x; });
  return (
    <View style={{ gap: 16, width, alignSelf: 'center' }}>
      <Animated.ScrollView horizontal onScroll={onScroll} scrollEventThrottle={1} showsHorizontalScrollIndicator={false} decelerationRate="fast" snapToInterval={step} disableIntervalMomentum style={{ overflow: 'visible', flexGrow: 0 }} contentContainerStyle={{ paddingHorizontal: side, gap }}>
        {cards.map((c, i) => <Slide key={i} i={i} at={at} w={w} still={still}>{c}</Slide>)}
      </Animated.ScrollView>
      <View style={{ flexDirection: 'row', gap: 6, justifyContent: 'center' }} accessibilityElementsHidden importantForAccessibility="no-hide-descendants">{cards.map((_, i) => <Dot key={i} i={i} at={at} tint={tint} />)}</View>
    </View>
  );
}
function Slide({ i, at, w, still, children }: { i: number; at: SharedValue<number>; w: number; still: boolean; children: React.ReactNode }) {
  return <Animated.View style={[{ width: w }, useAnimatedStyle(() => ({ transform: [{ scale: still ? 1 : 1 - 0.07 * Math.min(1, Math.abs(at.value - i)) }] }))]}>{children}</Animated.View>;
}
function Dot({ i, at, tint }: { i: number; at: SharedValue<number>; tint: string }) {
  return <Animated.View style={[{ height: 7, borderRadius: 3.5, backgroundColor: tint }, useAnimatedStyle(() => { const n = Math.min(1, Math.abs(at.value - i)); return { width: interpolate(n, [0, 1], [22, 7]), opacity: interpolate(n, [0, 1], [1, 0.2]) }; })]} />;
}

const s = StyleSheet.create({
  ball: { position: 'absolute', left: 0, width: 28, height: 28, borderRadius: 14, shadowColor: '#000', shadowOpacity: 0.18, shadowRadius: 4, shadowOffset: { width: 0, height: 1 }, elevation: 3 },
  lift: { shadowColor: '#000', shadowRadius: 16, shadowOffset: { width: 0, height: 6 } },
  menu: { borderCurve: 'continuous', shadowColor: '#000', shadowOpacity: 0.16, shadowRadius: 14, shadowOffset: { width: 0, height: 6 }, elevation: 6 },
  line: { position: 'absolute', left: 0, right: 0, top: 8.75, height: 2.5, borderRadius: 2 },
  holdWord: { fontSize: 17, fontWeight: '600', textAlign: 'center' },
});
