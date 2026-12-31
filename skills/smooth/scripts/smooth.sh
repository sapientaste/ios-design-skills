#!/bin/bash
# Smooth: how does your app move? Reads the code, or films the app that is open in the iOS Simulator and measures the film.
#   smooth.sh code [folder] [--json]
#   smooth.sh film [--seconds 6] [--udid ID] [--out dir] [--run "command that taps"]      films, you (or your AI tool) tap
#   smooth.sh film --video clip.mov [--out dir]                                            a recording you already have
# Never goes online. Changes nothing in your app or your Simulator. Keeps its own built checker in ~/Library/Caches/smooth-skill.
set -u
here="$(cd "$(dirname "$0")" && pwd)"
command -v swiftc >/dev/null || { echo "Smooth needs a Mac with Xcode." >&2; exit 2; }
blocked() { echo "BLOCKED: the sandbox of your AI tool stops this command from using the Simulator. Nothing was measured, so there is no result to report." >&2
  echo "Ask the person to allow it, then run the same command again outside the sandbox." >&2; exit 4; }
cache="$HOME/Library/Caches/smooth-skill"; own=(); mkdir -p "$cache" 2>/dev/null
# A sandboxed AI tool may not write there: build in the temporary folder instead.
{ : > "$cache/.try.$$"; } 2>/dev/null && rm -f "$cache/.try.$$" || { cache="${TMPDIR:-/tmp}/smooth-skill"; mkdir -p "$cache"; own=(-module-cache-path "$cache/modules"); }
bin="$cache/smooth-$(shasum "$here/smooth.swift" | cut -c1-10)"
[ -x "$bin" ] || { echo "First run on this Mac: getting ready takes about 20 seconds." >&2
  work="$(mktemp -d)"; cp "$here/smooth.swift" "$work/main.swift"
  swiftc -O -suppress-warnings ${own[@]+"${own[@]}"} "$work/main.swift" -o "$bin.new.$$" || { echo "Could not build the checker." >&2; exit 2; }
  mv "$bin.new.$$" "$bin"; }
mode="${1:-code}"; [ $# -gt 0 ] && shift
if [ "$mode" = code ]; then exec "$bin" code "${1:-.}" "${@:2}"; fi
[ "$mode" = film ] || { sed -n 2,6p "$0"; exit 2; }
sec=6; udid=""; out="$PWD/.smooth"; video=""; run=""
while [ $# -gt 0 ]; do case "$1" in --seconds) sec="$2"; shift 2;; --udid) udid="$2"; shift 2;; --out) out="$2"; shift 2;; --video) video="$2"; shift 2;; --run) run="$2"; shift 2;; *) echo "Unknown option: $1" >&2; exit 2;; esac; done
mkdir -p "$out"; [ -f "$out/.gitignore" ] || echo '*' > "$out/.gitignore"; rm -f "$out"/move-*.png
if [ -z "$video" ]; then
  xcrun simctl list devices booted 2>&1 | grep -q "CoreSimulatorService connection" && blocked
  if [ -z "$udid" ]; then list="$(xcrun simctl list devices booted | grep -E '\(Booted\)')"; n=$(printf '%s' "$list" | grep -c .)
    [ "$n" = 0 ] && { echo "No Simulator is running. Open your app in the Simulator first." >&2; exit 3; }
    [ "$n" -gt 1 ] && { echo "More than one Simulator is running. Pick one with --udid:" >&2; echo "$list" >&2; exit 3; }
    udid="$(printf '%s' "$list" | grep -oE '[0-9A-F]{8}(-[0-9A-F]{4}){3}-[0-9A-F]{12}')"; fi
  video="$out/film.mov"; log="$out/film.log"
  xcrun simctl io "$udid" recordVideo --codec h264 --force "$video" > "$log" 2>&1 & rec=$!
  trap 'kill -INT $rec 2>/dev/null' EXIT INT TERM
  for _ in $(seq 1 60); do grep -q "Recording started" "$log" && break; kill -0 $rec 2>/dev/null || { cat "$log" >&2; exit 3; }; sleep 0.1; done
  [ -n "$run" ] && echo "FILMING for $sec seconds." || echo "FILMING for $sec seconds. Tap now."
  [ -n "$run" ] && bash -c "$run" >/dev/null 2>&1
  sleep "$sec"; kill -INT $rec; wait $rec 2>/dev/null; trap - EXIT INT TERM
fi
"$bin" film "$video" "$out"
