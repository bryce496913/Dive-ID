#!/usr/bin/env bash
# Every check that needs Xcode, in one command. Run it on a Mac before merging app changes.
#
#   Tools/CI/local_xcode_checks.sh            # settings, all three builds, what they contain, unit + UI tests
#   Tools/CI/local_xcode_checks.sh --no-ui    # without the UI tests (faster)
#   Tools/CI/local_xcode_checks.sh --small    # also the UI tests on the smallest iPhone installed
#   SIMULATOR_ID=<udid> Tools/CI/local_xcode_checks.sh
#
# It ends with a short report, build/xcode-check-report.txt, made to be pasted back whole: versions,
# one line per check, and for a failure its first errors or failed tests. Your home folder's name is
# taken out of it. A step that didn't run is listed as skipped, never as passed.
#
# 1. Says what is missing if Xcode, its licence or a simulator is (needs Xcode 26 or later).
# 2. Resolves Debug, Release and Internal settings and validates them (validate_xcode_settings.py).
# 3. Builds Debug for testing, runs the unit tests, and the UI tests.
# 4. Builds Release and Internal, and checks that instrumentation is absent from Release and present
#    in the others (check_internal_instrumentation.py), and that the app health report and the
#    unapproved illustrations are in Debug only (Tools/PilotIllustrations/check_build.py).
# Builds go to a temporary directory that is removed at the end. Logs are kept only on failure.
# Nothing is signed, installed on a phone or uploaded.
set -o pipefail  # no -u: macOS bash 3.2 treats an empty array as unbound

cd "$(dirname "$0")/../.."
RUN_UI=1; SMALL=0
for option in "$@"; do
  case "$option" in
    --no-ui) RUN_UI=0 ;;
    --small) SMALL=1 ;;
    *) echo "Unknown option: $option. Use --no-ui or --small." >&2; exit 2 ;;
  esac
done
MINIMUM_XCODE=26
WORK="$(mktemp -d "${TMPDIR:-/tmp}/diveid-local-checks.XXXXXX")"
mkdir -p build
REPORT="build/xcode-check-report.txt"
FAILED=(); SKIPPED=()

say() { echo "$1"; echo "$1" >> "$REPORT"; }
step() { echo; echo "== $1"; }
private() { sed "s#$HOME#~#g"; }

# The first things worth reading in a log: compiler errors, then failed tests, then its end.
excerpt() {
  local log="$1" found
  found="$(grep -E "(error|fatal error): |^error: |Test [Cc]ase .* failed|^Testing failed|^FAIL|BUILD INTERRUPTED" "$log" | awk '!seen[$0]++' | head -12)"
  [ -n "$found" ] || found="$(tail -8 "$log")"
  echo "$found" | private | cut -c1-400 | sed 's/^/      /'
}
detail() {  # one figure worth having beside "ok"
  local tests warnings
  tests="$(grep -E "Executed [0-9]+ tests?" "$1" | tail -1 | sed -E 's/^[[:space:]]*//; s/ \([0-9]+ unexpected\)//')"
  warnings="$(grep -E "warning: " "$1" | sort -u | wc -l | tr -d ' ')"
  [ -n "$tests" ] && echo " ($tests)" && return
  [ "$warnings" != 0 ] && echo " ($warnings warnings)"
}
run() {  # run NAME COMMAND...: log to $WORK/NAME.log, record a failure without stopping
  local name="$1" began=$SECONDS; shift
  echo "   … $name"
  if "$@" > "$WORK/$name.log" 2>&1; then
    say "   ok       $name, $((SECONDS - began)) s$(detail "$WORK/$name.log")"
  else
    say "   FAILED   $name, $((SECONDS - began)) s"; FAILED+=("$name")
    excerpt "$WORK/$name.log" | tee -a "$REPORT"
    return 1
  fi
}
skip() { say "   skipped  $1: $2"; SKIPPED+=("$1"); }
finish() {
  echo | tee -a "$REPORT"
  # Only the logs are needed for a diagnosis.
  rm -rf "$WORK/debug" "$WORK/release" "$WORK/internal"
  if [ ${#FAILED[@]} -eq 0 ] && [ ${#SKIPPED[@]} -eq 0 ]; then
    rm -rf "$WORK"
    say "RESULT: all passed"
  elif [ ${#FAILED[@]} -eq 0 ]; then
    rm -rf "$WORK"
    say "RESULT: passed what ran. Not run: ${SKIPPED[*]}"
  else
    say "RESULT: FAILED: ${FAILED[*]}"
    echo "Full logs: $WORK (delete it when done)."
  fi
  echo "Report to paste back: $REPORT"
  [ ${#FAILED[@]} -eq 0 ]; exit $?
}
stop() { say "   FAILED   preflight: $1"; FAILED+=("preflight"); finish; }

echo "DIVE ID XCODE CHECK" > "$REPORT"
{ echo "commit $(git rev-parse --short HEAD 2>/dev/null || echo unknown)$([ -n "$(git status --porcelain 2>/dev/null)" ] && echo ", with uncommitted changes")"
  command -v sw_vers > /dev/null && echo "macOS $(sw_vers -productVersion), $(uname -m)"; } >> "$REPORT"

step "What this needs"
command -v xcodebuild > /dev/null || stop "xcodebuild isn't here. This runs on a Mac with Xcode $MINIMUM_XCODE or later."
VERSION="$(xcodebuild -version 2> "$WORK/xcodebuild.log")" || stop "Xcode isn't ready: $(head -2 "$WORK/xcodebuild.log" | tr '\n' ' ') Open Xcode once, or run: sudo xcode-select -s /Applications/Xcode.app"
say "$(echo "$VERSION" | tr '\n' ' ')"
MAJOR="$(echo "$VERSION" | sed -nE '1s/^Xcode ([0-9]+).*/\1/p')"
[ "${MAJOR:-0}" -ge "$MINIMUM_XCODE" ] || stop "Xcode $MINIMUM_XCODE or later is needed."
say "$(xcrun swift --version 2>/dev/null | head -1)"
command -v python3 > /dev/null || stop "python3 is missing. Run: xcode-select --install"

# Newest iOS first; "small" takes the smallest iPhone there is.
simulator() {
  xcrun simctl list devices available --json | python3 -c '
import json, re, sys
small = sys.argv[1] == "small"
candidates = []
for runtime, entries in json.load(sys.stdin)["devices"].items():
    match = re.search(r"iOS[- ](\d+)[-.](\d+)", runtime)
    if not match or int(match.group(1)) < 18:
        continue
    for device in entries:
        name = device.get("name", "")
        if not device.get("isAvailable") or not name.startswith("iPhone"):
            continue
        size = 0 if " SE" in name else 1 if "mini" in name else 2 if re.search(r"\d+e$", name) else 3
        if small and size == 3 or not small and size == 0:
            continue
        version = tuple(map(int, match.groups()))
        candidates.append(((-size, version) if small else version, name, device["udid"], ".".join(match.groups())))
candidates.sort(reverse=True)
if candidates:
    print(candidates[0][2] + "|" + candidates[0][1] + ", iOS " + candidates[0][3])' "$1"
}
if [ -z "${SIMULATOR_ID:-}" ]; then
  FOUND="$(simulator standard)"; SIMULATOR_ID="${FOUND%%|*}"
  [ -n "$SIMULATOR_ID" ] || stop "no iPhone simulator with iOS 18 or later. Add one in Xcode > Settings > Components, or set SIMULATOR_ID."
  say "Simulator: ${FOUND#*|}"
else
  say "Simulator: the one given"
fi
echo >> "$REPORT"

step "Build settings"
for config in Debug Release Internal; do
  run "settings-$config" bash -c "xcodebuild -project DiveID.xcodeproj -alltargets -configuration $config -sdk iphonesimulator \
    -showBuildSettings -json > '$WORK/settings-$config.json' && python3 -B Tools/CI/validate_xcode_settings.py '$WORK/settings-$config.json' $config"
done

COMMON=(-project DiveID.xcodeproj -scheme DiveID CODE_SIGNING_ALLOWED=NO)
DEST=(-destination "platform=iOS Simulator,id=$SIMULATOR_ID")

step "Debug build and tests"
if run debug-build xcodebuild "${COMMON[@]}" "${DEST[@]}" -derivedDataPath "$WORK/debug" build-for-testing; then
  run unit-tests xcodebuild "${COMMON[@]}" "${DEST[@]}" -derivedDataPath "$WORK/debug" -parallel-testing-enabled NO test-without-building -only-testing:DiveIDTests
  if [ "$RUN_UI" = 1 ]; then
    run ui-tests xcodebuild "${COMMON[@]}" "${DEST[@]}" -derivedDataPath "$WORK/debug" -parallel-testing-enabled NO test-without-building -only-testing:DiveIDUITests
  else skip ui-tests "--no-ui"; fi
  if [ "$SMALL" = 1 ]; then
    FOUND="$(simulator small)"
    if [ -n "$FOUND" ]; then
      say "   Small iPhone: ${FOUND#*|}"
      run ui-tests-small xcodebuild "${COMMON[@]}" -destination "platform=iOS Simulator,id=${FOUND%%|*}" -derivedDataPath "$WORK/debug" -parallel-testing-enabled NO test-without-building -only-testing:DiveIDUITests
    else skip ui-tests-small "no iPhone SE, mini or e simulator is installed"; fi
  fi
else
  skip unit-tests "the Debug build failed"; skip ui-tests "the Debug build failed"
fi

step "Release and Internal builds"
run release-build xcodebuild "${COMMON[@]}" "${DEST[@]}" -configuration Release -derivedDataPath "$WORK/release" build
run internal-build xcodebuild "${COMMON[@]}" "${DEST[@]}" -configuration Internal -derivedDataPath "$WORK/internal" build

step "What each build contains"
contents() {  # contents NAME CONFIGURATION instrumentation health pilots
  local app="$WORK/$1/Build/Products/$2-iphonesimulator/DiveID.app"
  if [ ! -d "$app" ]; then skip "contents-$1" "it wasn't built"; return; fi
  run "instrumentation-$1" python3 -B Tools/CI/check_internal_instrumentation.py --expect "$3" --health "$4" "$app"
  run "pilots-$1" python3 -B Tools/PilotIllustrations/check_build.py --expect "$5" "$app"
}
contents release Release absent absent absent
contents internal Internal present absent absent
contents debug Debug present present present

finish
