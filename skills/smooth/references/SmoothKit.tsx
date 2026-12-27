// SmoothKit: 12 moments that make an app feel right. React Native and Expo.
// Needs react-native-reanimated (3 or 4), react-native-gesture-handler, expo-haptics.
// Free, from Sapientaste (sapientaste.com). Copy it in, use what you need, delete the rest.
import React, { useEffect, useRef, useState } from 'react';
import { ActivityIndicator, LayoutChangeEvent, Pressable, PressableProps, StyleProp, StyleSheet, Text, TextStyle, View, ViewStyle } from 'react-native';
import Animated, {
  Easing, FadeIn, FadeOut, FadeOutDown, ReduceMotion, SlideInDown, cancelAnimation, interpolate, interpolateColor, runOnJS, useAnimatedStyle,
  useReducedMotion, useSharedValue, withDelay, withRepeat, withSequence, withSpring, withTiming,
} from 'react-native-reanimated';
import { Gesture, GestureDetector } from 'react-native-gesture-handler';
import * as Haptics from 'expo-haptics';

// The only timings an app needs. Reduce Motion: springs jump to the end by themselves, fades stay.
export const smooth = {
  surface: { mass: 1, stiffness: 322, damping: 36 },   // sheets, pages: arrives and stops
  object: { mass: 1, stiffness: 224, damping: 24 },    // pills, cards, ticks: a little life
  open: { mass: 1, stiffness: 247, damping: 27 },      // a card that opens and all it pushes
  press: { mass: 1, stiffness: 816, damping: 51 },     // finger down, finger up
  fade: { duration: 180, easing: Easing.out(Easing.quad), reduceMotion: ReduceMotion.Never },
};
const fadeIn = FadeIn.duration(180).reduceMotion(ReduceMotion.Never);
const AnimatedPressable = Animated.createAnimatedComponent(Pressable);
type Box = { style?: StyleProp<ViewStyle>; children?: React.ReactNode };

/** 1 · Press. Every button answers while the finger is down. */
export function SmoothPress({ style, children, onPressIn, onPressOut, ...rest }: Omit<PressableProps, 'style' | 'children'> & Box) {
  const down = useSharedValue(0);
  const look = useAnimatedStyle(() => ({ transform: [{ scale: 1 - 0.03 * down.value }], opacity: 1 - 0.08 * down.value }));
  return (
    <AnimatedPressable accessibilityRole="button" {...rest} style={[style, look]}
      onPressIn={(e) => { down.value = withSpring(1, smooth.press); onPressIn?.(e); }}
      onPressOut={(e) => { down.value = withSpring(0, smooth.press); onPressOut?.(e); }}>
      {children}
    </AnimatedPressable>
  );
}

/** 2 · Choose. The pill travels to the new choice. */
export function SmoothSegments({ options, index, onChange, tint = '#111', track = '#F0F0F0', on = '#fff', off = '#111' }:
  { options: string[]; index: number; onChange: (i: number) => void; tint?: string; track?: string; on?: string; off?: string }) {
  const w = useSharedValue(0);
  const at = useSharedValue(index);
  useEffect(() => { at.value = withSpring(index, smooth.object); }, [index, at]);
  const pill = useAnimatedStyle(() => ({ width: w.value, transform: [{ translateX: at.value * w.value }] }));
  return (
    <View style={[s.track, { backgroundColor: track }]}>
      <View style={s.row} onLayout={(e: LayoutChangeEvent) => { w.value = e.nativeEvent.layout.width / options.length; }}>
        <Animated.View style={[s.pill, { backgroundColor: tint }, pill]} />
        {options.map((o, i) => (
          <Pressable key={o} style={s.segment} accessibilityRole="button" accessibilityState={{ selected: i === index }}
            onPress={() => { if (i !== index) { Haptics.selectionAsync(); onChange(i); } }}>
            <SegmentWord at={at} i={i} on={on} off={off}>{o}</SegmentWord>
          </Pressable>
        ))}
      </View>
    </View>
  );
}
function SegmentWord({ at, i, on, off, children }: { at: { value: number }; i: number; on: string; off: string; children: string }) {
  const c = useAnimatedStyle(() => ({ color: interpolateColor(Math.min(1, Math.abs(at.value - i)), [0, 1], [on, off]) }));
  return <Animated.Text style={[s.word, c]}>{children}</Animated.Text>;
}

/** 3 · Done. The circle fills, the tick grows in from 0.7, one tap in the finger. */
export function SmoothCheck({ done, tint = '#1F7D59', mark = '#fff', ring = '#8E8E93', size = 28, haptic = true }: { done: boolean; tint?: string; mark?: string; ring?: string; size?: number; haptic?: boolean }) {
  const p = useSharedValue(done ? 1 : 0);
  const first = useRef(true);
  useEffect(() => {
    p.value = withSpring(done ? 1 : 0, smooth.object);
    if (done && haptic && !first.current) Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success);
    first.current = false;
  }, [done, p, haptic]);
  const fill = useAnimatedStyle(() => ({ opacity: Math.min(1, p.value * 1.6), transform: [{ scale: 0.8 + 0.2 * p.value }] }));
  const tick = useAnimatedStyle(() => ({ opacity: interpolate(p.value, [0.3, 0.8], [0, 1], 'clamp'), transform: [{ rotate: '45deg' }, { scale: interpolate(p.value, [0.3, 1], [0.7, 1]) }] }));
  return (
    <View style={{ width: size, height: size, borderRadius: size / 2, borderWidth: done ? 0 : 1.75, borderColor: ring, alignItems: 'center', justifyContent: 'center' }}>
      <Animated.View style={[StyleSheet.absoluteFill, { backgroundColor: tint, borderRadius: size / 2 }, fill]} />
      <Animated.View style={[{ width: size * 0.24, height: size * 0.44, borderRightWidth: size * 0.09, borderBottomWidth: size * 0.09, borderColor: mark, marginTop: -size * 0.08 }, tick]} />
    </View>
  );
}

/** 4 · Count. Only the digits that change roll, the way the number went. */
export function SmoothNumber({ value, format = String, style }: { value: number; format?: (n: number) => string; style?: StyleProp<TextStyle> }) {
  const before = useRef(value);
  const up = value >= before.current;
  useEffect(() => { before.current = value; }, [value]);
  const chars = format(value).split('');
  return (
    <View style={s.row} accessible accessibilityLabel={format(value)}>
      {chars.map((c, i) => <Digit key={chars.length - i} char={c} up={up} style={style} />)}
    </View>
  );
}
function Digit({ char, up, style }: { char: string; up: boolean; style?: StyleProp<TextStyle> }) {
  const last = useRef(char);
  const y = useSharedValue(0);
  useEffect(() => { if (last.current !== char) { last.current = char; y.value = up ? 1 : -1; y.value = withSpring(0, smooth.surface); } }, [char, up, y]);
  const look = useAnimatedStyle(() => ({ opacity: 1 - Math.min(1, Math.abs(y.value)), transform: [{ translateY: y.value * 14 }] }));
  return <Animated.Text style={[{ fontVariant: ['tabular-nums'] }, style, look]}>{char}</Animated.Text>;
}

/** 5 · Open in place. The card grows, the list makes room, the words come in while it is still moving. */
export function SmoothCard({ open, onToggle, head, children, style }: Box & { open: boolean; onToggle: () => void; head: React.ReactNode }) {
  const p = useSharedValue(open ? 1 : 0);
  const h = useSharedValue(0);
  useEffect(() => { p.value = withSpring(open ? 1 : 0, smooth.open); }, [open, p]);
  const body = useAnimatedStyle(() => ({ height: h.value * Math.max(0, p.value), opacity: interpolate(p.value, [0.15, 0.7], [0, 1], 'clamp') }));
  return (
    <View style={style}>
      <Pressable onPress={onToggle} accessibilityRole="button" accessibilityState={{ expanded: open }}>{head}</Pressable>
      <Animated.View style={[{ overflow: 'hidden' }, body]} accessibilityElementsHidden={!open} importantForAccessibility={open ? 'auto' : 'no-hide-descendants'}>
        <View style={s.measure} onLayout={(e) => { h.value = e.nativeEvent.layout.height; }}>{children}</View>
      </Animated.View>
    </View>
  );
}

/** 6 · Arrive. A list comes in as one wave. */
export function SmoothArrive({ index, style, children }: Box & { index: number }) {
  const still = useReducedMotion();
  const p = useSharedValue(0);
  useEffect(() => { p.value = withDelay(Math.min(index, 6) * 30, still ? withTiming(1, smooth.fade) : withSpring(1, smooth.surface)); }, [index, p, still]);
  const look = useAnimatedStyle(() => ({ opacity: p.value, transform: [{ translateY: still ? 0 : (1 - p.value) * 14 }] }));
  return <Animated.View style={[style, look]}>{children}</Animated.View>;
}

/** 7 · Swap. The next step comes from the side it lives on; give each step its own `page`. */
export function SmoothSwap({ page, forward = true, style, children }: Box & { page: string | number; forward?: boolean }) {
  return <SwapPage key={page} from={forward ? 28 : -28} style={style}>{children}</SwapPage>;
}
function SwapPage({ from, style, children }: Box & { from: number }) {
  const still = useReducedMotion();
  const p = useSharedValue(0);
  useEffect(() => { p.value = still ? withTiming(1, smooth.fade) : withSpring(1, smooth.surface); }, [p, still]);
  const look = useAnimatedStyle(() => ({ opacity: p.value, transform: [{ translateX: still ? 0 : (1 - p.value) * from }] }));
  return <Animated.View style={[style, look]}>{children}</Animated.View>;
}

/** 8 · Send. The button itself becomes the wait, then the answer. */
export type SendState = 'ready' | 'working' | 'done' | 'failed';
export function SmoothSendButton({ title, state, onPress, tint = '#0A66FF', label = '#fff', again = 'Try again' }:
  { title: string; state: SendState; onPress: () => void; tint?: string; label?: string; again?: string }) {
  const round = state === 'working' || state === 'done';
  const full = useSharedValue(0);
  const p = useSharedValue(round ? 1 : 0);
  useEffect(() => {
    p.value = withSpring(round ? 1 : 0, smooth.open);
    if (state === 'done') Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success);
  }, [state, round, p]);
  const box = useAnimatedStyle(() => (full.value ? { width: interpolate(p.value, [0, 1], [full.value, 54], 'clamp') } : { width: '100%' }));
  return (
    <View style={s.center} onLayout={(e) => { full.value = e.nativeEvent.layout.width; }}>
      <SmoothShake wrong={state === 'failed'} style={s.center}>
        <Animated.View style={box}>
          <SmoothPress disabled={round} onPress={onPress} accessibilityLabel={state === 'done' ? 'Done' : state === 'failed' ? again : title}
            accessibilityState={{ busy: state === 'working', disabled: round }} style={[s.send, { backgroundColor: tint }]}>
            <Animated.View key={state} style={s.face} entering={FadeIn.duration(180).delay(80).reduceMotion(ReduceMotion.Never)} exiting={FadeOut.duration(80).reduceMotion(ReduceMotion.Never)}>
              {state === 'working' ? <ActivityIndicator color={label} /> : <Text numberOfLines={1} style={[s.sendWord, { color: label }]}>{state === 'done' ? '✓' : state === 'failed' ? again : title}</Text>}
            </Animated.View>
          </SmoothPress>
        </Animated.View>
      </SmoothShake>
    </View>
  );
}

/** 9 · No. Three small swings, a third of a second. Say what went wrong in words next to it. */
export function SmoothShake({ wrong, style, children }: Box & { wrong: boolean }) {
  const x = useSharedValue(0);
  useEffect(() => {
    if (!wrong) return;
    Haptics.notificationAsync(Haptics.NotificationFeedbackType.Error);
    x.value = withSequence(withTiming(-6, { duration: 60 }), withTiming(6, { duration: 90 }), withTiming(-3, { duration: 90 }), withTiming(0, { duration: 90 }));
  }, [wrong, x]);
  const look = useAnimatedStyle(() => ({ transform: [{ translateX: x.value }] }));
  return <Animated.View style={[style, look]}>{children}</Animated.View>;
}

/** 10 · Wait. First load: nothing for 0.3 s, then grey shapes. Loading again: what is there stays, a little paler. */
export function SmoothWait({ loading, shape, children }: { loading: boolean; shape: React.ReactNode; children: React.ReactNode }) {
  const still = useReducedMotion();
  const [late, setLate] = useState(false);
  const [seen, setSeen] = useState(!loading);
  const dim = useSharedValue(1);
  useEffect(() => {
    if (!loading) { setLate(false); setSeen(true); cancelAnimation(dim); dim.value = withTiming(1, smooth.fade); return; }
    const t = setTimeout(() => {
      setLate(true);
      dim.value = seen ? withTiming(0.45, smooth.fade) : still ? 1 : withRepeat(withTiming(0.55, { duration: 900 }), -1, true);
    }, 300);
    return () => clearTimeout(t);
  }, [loading, still, seen, dim]);
  const look = useAnimatedStyle(() => ({ opacity: dim.value }));
  if (!loading || seen) return <Animated.View entering={fadeIn}><Animated.View style={look}>{children}</Animated.View></Animated.View>;
  return late ? <Animated.View key="shape" entering={fadeIn} accessibilityLabel="Loading"><Animated.View style={look}>{shape}</Animated.View></Animated.View> : null;
}

/** 11 · Throw. Stays under the finger, keeps the speed it was thrown with. Always add two buttons that do the same. */
export function SmoothThrow({ onAway, style, children }: Box & { onAway: (toRight: boolean) => void }) {
  const still = useReducedMotion();
  const x = useSharedValue(0);
  const seen = useSharedValue(1);
  const start = useSharedValue(0);
  const pan = Gesture.Pan().activeOffsetX([-8, 8])
    .onStart(() => { cancelAnimation(x); start.value = x.value; })
    .onUpdate((e) => { x.value = start.value + e.translationX; })
    .onEnd((e) => {
      const land = x.value + e.velocityX * 0.15;
      if (Math.abs(land) > 130 && land * x.value > 0) {
        const right = land > 0;
        if (still) { seen.value = withTiming(0, smooth.fade, (ok) => { if (ok) runOnJS(onAway)(right); }); return; }   // fades where it is
        const end = right ? 520 : -520;
        // leaves at the speed of the finger and is gone at once: a spring would keep the Undo message waiting while it settles
        const ms = Math.min(260, Math.max(120, (Math.abs(end - x.value) / Math.max(1, Math.abs(e.velocityX))) * 1000));
        x.value = withTiming(end, { duration: ms, easing: Easing.linear }, (ok) => { if (ok) runOnJS(onAway)(right); });
      } else x.value = withSpring(0, { ...smooth.object, velocity: e.velocityX });
    });
  const look = useAnimatedStyle(() => ({ opacity: seen.value, transform: [{ translateX: x.value }, { rotate: still ? '0deg' : `${x.value / 24}deg` }] }));
  return <GestureDetector gesture={pan}><Animated.View style={[style, look]}>{children}</Animated.View></GestureDetector>;
}

/** 12 · Undo. Comes up from where the thumb is, leaves by itself after 4 seconds. */
export function SmoothToast({ message, onUndo, onGone }: { message: string | null; onUndo?: () => void; onGone: () => void }) {
  const still = useReducedMotion();
  const gone = useRef(onGone);
  gone.current = onGone;
  useEffect(() => { if (!message) return; const t = setTimeout(() => gone.current(), 4000); return () => clearTimeout(t); }, [message]);
  if (!message) return null;
  return (
    <Animated.View key={message} style={s.toast}
      entering={still ? fadeIn : SlideInDown.springify().mass(1).stiffness(322).damping(36)}
      exiting={still ? FadeOut.duration(160).reduceMotion(ReduceMotion.Never) : FadeOutDown.duration(160)} accessibilityLiveRegion="polite">
      <Text style={s.toastWord}>{message}</Text>
      {onUndo ? <Pressable hitSlop={12} accessibilityRole="button" onPress={() => { onUndo(); onGone(); }}><Text style={[s.toastWord, { fontWeight: '700' }]}>Undo</Text></Pressable> : null}
    </Animated.View>
  );
}

const s = StyleSheet.create({
  row: { flexDirection: 'row' }, center: { width: '100%', alignItems: 'center' },
  track: { borderRadius: 999, padding: 4 }, pill: { position: 'absolute', top: 0, bottom: 0, left: 0, borderRadius: 999 },
  segment: { flex: 1, minHeight: 44, alignItems: 'center', justifyContent: 'center' }, word: { fontSize: 15, fontWeight: '500' },
  measure: { position: 'absolute', left: 0, right: 0, top: 0 },
  send: { height: 54, borderRadius: 27, alignItems: 'center', justifyContent: 'center' }, sendWord: { fontSize: 17, fontWeight: '600' },
  face: { position: 'absolute', width: 260, alignSelf: 'center', alignItems: 'center' },
  toast: { position: 'absolute', bottom: 24, alignSelf: 'center', flexDirection: 'row', gap: 16, alignItems: 'center', minHeight: 50, paddingHorizontal: 20, borderRadius: 25, backgroundColor: '#212121' },
  toastWord: { color: '#fff', fontSize: 15, fontWeight: '500' },
});
