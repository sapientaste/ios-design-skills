#!/bin/bash
# Slop Check: photograph the app that is open in the iOS Simulator in light, dark and largest text, then measure it.
#   slopcheck.sh [--udid ID] [--src project-dir] [--brand] [--out dir]      the app must be open on the screen to check
#   slopcheck.sh --image light.png [--dark d.png] [--large l.png] [--src dir] [--brand]      check pictures you already have
# Your Simulator's appearance and text size are put back at the end. This script never goes online.
set -u
here="$(cd "$(dirname "$0")" && pwd)"; udid=""; out="$PWD/.slopcheck"; image=""; pass=()
while [ $# -gt 0 ]; do case "$1" in
  --udid) udid="$2"; shift 2;; --out) out="$2"; shift 2;; --image) image="$2"; shift 2;;
  --brand|--json) pass+=("$1"); shift;; --src|--dark|--large) pass+=("$1" "$2"); shift 2;;
  *) echo "Unknown option: $1" >&2; exit 2;; esac; done
command -v swiftc >/dev/null && xcrun --find simctl >/dev/null 2>&1 || { echo "Slop Check needs a Mac with Xcode." >&2; exit 2; }
mkdir -p "$out"; [ -f "$out/.gitignore" ] || echo '*' > "$out/.gitignore"
blocked() { echo "BLOCKED: the sandbox of your AI tool stops this command from using the text reader or the Simulator. Nothing was measured, so there is no result to report." >&2
  echo "Ask the person to allow it, then run the same command again outside the sandbox." >&2; exit 4; }
cache="$HOME/Library/Caches/slop-check"; own=(); mkdir -p "$cache" 2>/dev/null
# A sandboxed AI tool may not write there: build in the temporary folder instead.
{ : > "$cache/.try.$$"; } 2>/dev/null && rm -f "$cache/.try.$$" || { cache="${TMPDIR:-/tmp}/slop-check"; mkdir -p "$cache"; own=(-module-cache-path "$cache/modules"); }
bin="$cache/slopcheck-$(shasum "$here/slopcheck.swift" | cut -c1-10)"
[ -x "$bin" ] || { echo "First run on this Mac: getting the text reader ready takes about a minute. After that a check takes about 10 seconds." >&2
  swiftc -O ${own[@]+"${own[@]}"} "$here/slopcheck.swift" -o "$bin.new.$$" && mv "$bin.new.$$" "$bin" || { echo "Could not build the checker." >&2; exit 2; }; }
if [ -n "$image" ]; then "$bin" "$image" ${pass[@]+"${pass[@]}"} --mark "$out/marked.png" --look "$out"; code=$?; [ $code = 4 ] && blocked; exit $code; fi
xcrun simctl list devices booted 2>&1 | grep -q "CoreSimulatorService connection" && blocked
if [ -z "$udid" ]; then
  list="$(xcrun simctl list devices booted | grep -E '\(Booted\)')"; n=$(printf '%s' "$list" | grep -c .)
  [ "$n" = 0 ] && { echo "No Simulator is running. Open your app in the Simulator, on the screen you want checked." >&2; exit 3; }
  [ "$n" -gt 1 ] && { echo "More than one Simulator is running. Pick one with --udid:" >&2; echo "$list" >&2; exit 3; }
  udid="$(printf '%s' "$list" | grep -oE '[0-9A-F]{8}(-[0-9A-F]{4}){3}-[0-9A-F]{12}')"; fi
look="$(xcrun simctl ui "$udid" appearance 2>/dev/null)"; size="$(xcrun simctl ui "$udid" content_size 2>/dev/null)"
case "$look" in light|dark) ;; *) echo "That Simulator is not running or not answering. Open it with the app on screen and run again." >&2; exit 3;; esac
# A run that was cut off (or is still going) left a note of the real settings: use those, not the test settings it left behind.
was="$cache/$udid.was"; [ -n "$(find "$was" -mmin -15 2>/dev/null)" ] && read -r look size < "$was"
echo "$look $size" > "$was"
back() { xcrun simctl ui "$udid" appearance "$look"; xcrun simctl ui "$udid" content_size "$size"; rm -f "$was"; }; trap back EXIT; trap 'exit 130' INT TERM
snap() { xcrun simctl ui "$udid" appearance "$1"; xcrun simctl ui "$udid" content_size "$2"; sleep 2; xcrun simctl io "$udid" screenshot "$out/$3.png" >/dev/null 2>&1 || { echo "Could not take a screenshot." >&2; exit 3; }; }
snap light large light; snap dark large dark; snap light accessibility-extra-extra-extra-large large
"$bin" "$out/light.png" --dark "$out/dark.png" --large "$out/large.png" ${pass[@]+"${pass[@]}"} --mark "$out/marked.png" --look "$out"; code=$?; [ $code = 4 ] && blocked; exit $code
