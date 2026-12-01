---
name: ios-ettrace-performance
description: Capture and interpret iOS Simulator CPU/latency profiles using symbolicated ETTrace flamegraphs or Xcode Instruments CLI (xctrace). Use when profiling app launch or runtime latency, comparing traces before and after fixes, or finding CPU-heavy stacks.
---

# iOS ETTrace & xctrace Performance Profiling (Antigravity)

Use this skill to capture focused, symbolicated CPU/latency profiles from an iOS Simulator app. Pair it with `../ios-debugger-agent/SKILL.md` (`build-ios-apps_xcodebuildmcp`) when the task also needs Simulator build, install, launch, UI driving, logs, or screenshots.

> **Antigravity Sandbox Note**: Building/profiling Simulator apps (`xcodebuild`, `ettrace --simulator`, `xcrun xctrace`) requires `BypassSandbox: true` in `run_command`. Post-capture flamegraph analysis (`analyze_flamegraph_json.py`) runs inside the Standard Sandbox (`BypassSandbox: false`).

## Core Workflow (ETTrace — High-Precision Flamegraphs)

1. Pick one focused flow and write down the exact start and stop points.
2. Build the exact simulator app that will be installed and profiled.
3. Temporarily link `ETTrace.xcframework` into that app target for simulator/debug profiling.
4. Collect UUID-matched dSYMs for the app executable and embedded dynamic frameworks (`collect_ios_dsyms.sh`).
5. Capture one launch or runtime trace via `scripts/run_ettrace_pty.py`.
6. Preserve the processed flamegraph JSON immediately after the run.
7. Analyze only the processed JSON (`analyze_flamegraph_json.py`) and report the flow, artifacts, hotspots, and caveats.

Avoid broad "use the app for a while" captures. One trace should correspond to one user-visible flow.

## Setup

Use a writable run folder for each profiling session:

```bash
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
if [ -z "${RUN_DIR:-}" ]; then
  RUN_DIR="$(mktemp -d "${TMPDIR:-/tmp}/agy-ios-ettrace.XXXXXX")"
fi
mkdir -p "$RUN_DIR"
```

Ensure the `ettrace` runner CLI is installed (`brew install emergetools/homebrew-tap/ettrace`).
`ettrace` is the host-side macOS runner. The app must also link an `ETTrace.xcframework` for the iOS Simulator architecture.
This workflow is validated for ETTrace v1.1.0 processed `output_<thread>.json` files with top-level `nodes`.

## Link ETTrace Into The App

Wire ETTrace into the exact app target being profiled. Keep the integration in a clearly temporary patch and remove it when the profiling task is done unless the user explicitly asks to keep it.

Preferred options:
- Reuse an existing simulator-compatible `ETTrace.xcframework` if the repo already vendors one.
- If none exists, build a simulator-only copy into `RUN_DIR` from the upstream ETTrace package (`BypassSandbox: true`):

```bash
ETTRACE_TAG="${ETTRACE_TAG:-v1.1.0}"
ETTRACE_SRC="$RUN_DIR/ETTrace-src"
if [ ! -d "$ETTRACE_SRC" ]; then
  git clone --depth 1 --branch "$ETTRACE_TAG" https://github.com/EmergeTools/ETTrace "$ETTRACE_SRC"
fi

rm -rf "$RUN_DIR/ETTrace-iphonesimulator.xcarchive" "$RUN_DIR/ETTrace.xcframework"
pushd "$ETTRACE_SRC" >/dev/null
xcodebuild archive \
  -scheme ETTrace \
  -archivePath "$RUN_DIR/ETTrace-iphonesimulator.xcarchive" \
  -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' \
  BUILD_LIBRARY_FOR_DISTRIBUTION=YES \
  INSTALL_PATH='Library/Frameworks' \
  SKIP_INSTALL=NO \
  CLANG_CXX_LANGUAGE_STANDARD=c++17

xcodebuild -create-xcframework \
  -framework "$RUN_DIR/ETTrace-iphonesimulator.xcarchive/Products/Library/Frameworks/ETTrace.framework" \
  -output "$RUN_DIR/ETTrace.xcframework"
popd >/dev/null
```

For Bazel apps, a temporary import usually looks like:

```python
load("@rules_apple//apple:apple.bzl", "apple_dynamic_xcframework_import")

package(default_visibility = ["//visibility:public"])

apple_dynamic_xcframework_import(
    name = "ETTrace",
    xcframework_imports = glob(["ETTrace.xcframework/**"]),
)
```

For Xcode projects, temporarily add the simulator `ETTrace.xcframework` to the app target's Link Binary With Libraries / Embed Frameworks phases for the debug simulator build you are profiling, confirm launch logs print `Starting ETTrace`, and remove that wiring after profiling. Profile only one ETTrace-instrumented simulator app at a time because simulator mode listens on a fixed localhost port.

## Symbolication Gate

Do not draw conclusions from an unsymbolicated flamegraph. Ensure `DEBUG_INFORMATION_FORMAT=dwarf-with-dsym` when building, then collect UUID-matched dSYMs after the final build that produced the installed app:

```bash
SKILL_DIR="$HOME/.gemini/config/plugins/build-ios-apps/skills/ios-ettrace-performance"
APP="<path-to-built-simulator-App.app>"
DSYMS="$RUN_DIR/dsyms"

"$SKILL_DIR/scripts/collect_ios_dsyms.sh" \
  --app "$APP" \
  --out-dir "$DSYMS" \
  --search-root "$(dirname "$APP")" \
  --search-root "$PWD" \
  --extra-dsym "$RUN_DIR/ETTrace-iphonesimulator.xcarchive/dSYMs/ETTrace.framework.dSYM"
```

Add `--require-framework <FrameworkName>` for app-owned dynamic frameworks that must symbolicate; use `--require-all-frameworks` only when every embedded framework is app-owned or expected to have symbols.

Verify UUIDs directly when needed:

```bash
dwarfdump --uuid "$APP/$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$APP/Info.plist")"
find "$DSYMS" -maxdepth 1 -type d -name '*.dSYM' -print -exec dwarfdump --uuid {} \;
```

After ETTrace exits, read its symbolication summary. Treat meaningful first-party "have library but no symbol" lines as a failed trace unless they are tiny noise.

## Capture in Antigravity (PTY Runner + Background Task)

`ettrace` requires an interactive pseudo-terminal (TTY). Because `run_command` uses non-TTY pipes by default, invoke `ettrace` through the bundled `scripts/run_ettrace_pty.py` wrapper (`BypassSandbox: true`, `WaitMsBeforeAsync: 5000`). Use `manage_task` (`Action: "send_input"`) to send Enter/stop signals when capturing interactive runtime flows, or pass `--stop-after <seconds>` for timed captures:

### Launch Traces
```bash
SKILL_DIR="$HOME/.gemini/config/plugins/build-ios-apps/skills/ios-ettrace-performance"
CAPTURE_MARKER="$RUN_DIR/.ettrace-capture-start"
: > "$CAPTURE_MARKER"
find "$RUN_DIR" -maxdepth 1 \( -name 'output.json' -o -name 'output_*.json' \) -delete
python3 "$SKILL_DIR/scripts/run_ettrace_pty.py" --cwd "$RUN_DIR" -- \
  ettrace --simulator --launch --verbose --dsyms "$DSYMS"
```
Use `--launch` only when measuring startup or first render. For first-launch-after-install traces, temporarily set `ETTraceRunAtStartup=YES` in `Info.plist`, run `ettrace --simulator`, and launch from Simulator.

### Runtime Flow Traces
```bash
SKILL_DIR="$HOME/.gemini/config/plugins/build-ios-apps/skills/ios-ettrace-performance"
CAPTURE_MARKER="$RUN_DIR/.ettrace-capture-start"
: > "$CAPTURE_MARKER"
find "$RUN_DIR" -maxdepth 1 \( -name 'output.json' -o -name 'output_*.json' \) -delete
python3 "$SKILL_DIR/scripts/run_ettrace_pty.py" --cwd "$RUN_DIR" -- \
  ettrace --simulator --verbose --dsyms "$DSYMS"
```
Start from a stable screen, start the background ETTrace task, drive the single focused UI flow via `build-ios-apps_xcodebuildmcp` (`tap`, `swipe`, etc.), wait until visible work completes, then stop the runner via `manage_task` (`Action: "send_input"`, `Input: "\n"` or Ctrl-C `"\u0003"`). Add `--multi-thread` when off-main-thread attribution is needed.

## Preserve & Analyze Outputs

Preserve fresh `output_<thread-id>.json` files immediately so subsequent runs cannot overwrite them (`BypassSandbox: false`):

```bash
SKILL_DIR="$HOME/.gemini/config/plugins/build-ios-apps/skills/ios-ettrace-performance"
PRESERVED_DIR="$(mktemp -d "$RUN_DIR/run-$(date +%Y%m%d-%H%M%S).XXXXXX")"
: > "$PRESERVED_DIR/summary.txt"
if [ ! -e "$CAPTURE_MARKER" ]; then
  echo "error: capture marker missing; start a fresh ETTrace capture before preserving outputs" >&2
  exit 1
fi
find "$RUN_DIR" -maxdepth 1 -name 'output_*.json' -newer "$CAPTURE_MARKER" -print | while IFS= read -r json; do
  preserved="$PRESERVED_DIR/${json##*/}"
  cp "$json" "$preserved"
  {
    echo "## ${preserved##*/}"
    python3 "$SKILL_DIR/scripts/analyze_flamegraph_json.py" "$preserved"
  } >> "$PRESERVED_DIR/summary.txt"
done
if [ ! -s "$PRESERVED_DIR/summary.txt" ]; then
  echo "error: no fresh processed ETTrace output JSON found in $RUN_DIR" >&2
  exit 1
fi
```

Analyze only processed `output_*.json` files in `RUN_DIR` (never `output.json` or raw `emerge-output/output.json`).

## Zero-Modification Alternative: Xcode Instruments CLI (`xcrun xctrace`)

When you cannot modify project build phases to link `ETTrace.xcframework` or need Apple's native `Time Profiler` / `SwiftUI` / `Hangs` templates directly, capture an `.trace` bundle via `xcrun xctrace` (`BypassSandbox: true`):

```bash
TRACE_OUT="$RUN_DIR/profile.trace"
# Attach by numeric Simulator PID (resolve via `xcrun simctl spawn <udid> launchctl list`) or launch built .app:
xcrun xctrace record \
  --template 'Time Profiler' \
  --device "<simulator-udid>" \
  --time-limit 8s \
  --no-prompt \
  --output "$TRACE_OUT" \
  --attach "<numeric-pid>"

# Inspect recorded tables and export XML data:
xcrun xctrace export --input "$TRACE_OUT" --toc
xcrun xctrace export --input "$TRACE_OUT" --xpath '/trace-toc/run[@number="1"]/data/table[@schema="time-profile"]' > "$RUN_DIR/time-profile.xml"
```

## Read & Report The Profile

Report:
- Exact flow, app build, simulator model/runtime, and run count
- Processed flamegraph JSON or `.trace` artifact paths
- Top active leaves and inclusive first-party stacks with sample weights or percentages
- Whether symbols were complete for app-owned binaries
- Caveats (first-run setup, simulator-only cost, network variance, or low sample count)
- Before/after deltas only when the same flow was captured with comparable setup

## Cleanup
Remove temporary ETTrace app wiring when profiling is complete unless the user asked to keep it.
