---
name: ios-simulator-browser
description: Stream and mirror an iOS Simulator into Antigravity's browser and render SwiftUI previews from importable Swift packages in Simulator with live hot reload (or capture Xcode Canvas previews). Use when a user wants to watch or interact with an iOS app in the browser, preview SwiftUI views outside Xcode Canvas, hot-reload Swift package previews, or capture visual proof.
---

# iOS Simulator Browser & SwiftUI Previews (Antigravity)

## 1. Simulator Browser Mirroring Workflow (`serve-sim`)

1. Obtain an explicit Simulator UDID from `build-ios-apps_xcodebuildmcp` (`list_sims`) or `xcrun simctl list devices available` (`BypassSandbox: true`). Ensure the simulator is booted (`boot_sim`).
2. Start `serve-sim` pinned to that Simulator UDID via `run_command` with `BypassSandbox: true`, `IsDaemon: true`, and `WaitMsBeforeAsync: 5000` (so `serve-sim` serves both the helper stream on port `3100` and the interactive HTML web UI on `http://localhost:3200` — note that `--detach` only starts the port-3100 MJPEG/WS helper without the port-3200 web UI):
   ```bash
   export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
   SIM="<simulator-udid>"
   serve-sim --kill "$SIM" >/dev/null 2>&1 || true
   exec serve-sim "$SIM"
   ```
   (If `serve-sim` is not installed globally, replace `exec serve-sim "$SIM"` with `exec npx --yes serve-sim@latest "$SIM"`.)
3. Open and verify the printed local preview URL (default `http://localhost:3200`) using Antigravity's **`browser` subagent** (`invoke_subagent` with `TypeName: "browser"`, `Model: "flash"`):
   - Instruct the `browser` subagent to navigate to the exact `serve-sim` URL, confirm that a live Simulator frame is visibly rendered (not a blank/connecting canvas), interact if needed, and capture a screenshot.
4. Cleanup Rules:
   - When finished, stop the managed task via `manage_task` (`Action: "kill"`) and/or run `serve-sim --kill "$SIM"` (`BypassSandbox: true`).
   - **Never** run an unscoped `serve-sim --kill` without `"$SIM"`, as another session may own a different Simulator stream.

## 2. SwiftUI Package Preview + Live Hot Reload Workflow

Use the bundled launcher when the requested `#Preview` or `PreviewProvider` declarations live in an importable Swift Package (`Package.swift`). It generates a disposable host Xcode project (`PreviewHost` + `PreviewReloadPlugin` dylib) in `/tmp/swiftui-preview-browser/` **without modifying the user's repository**, installs and launches it on Simulator, and hot-swaps recompiled dylibs in-process (`dlopen`/`dlsym`) on file edits without changing PID!

### Live Watch Mode (Hot Reload)
Launch with `run_command` (`BypassSandbox: true`, `IsDaemon: true`, `WaitMsBeforeAsync: 10000`):

```bash
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
SKILL_DIR="$HOME/.gemini/config/plugins/build-ios-apps/skills/ios-simulator-browser"
node "$SKILL_DIR/scripts/swiftui-preview-browser.mjs" \
  /absolute/path/to/Package.swift \
  --package-target "<TargetName>" \
  --device "<simulator-udid>"
```

- **Watch mode is enabled by default**: when you edit a Swift file in the package, inspect the daemon task output with `manage_task` (`Action: "status"`) to confirm `hot reloaded package preview ... in pid ...`.
- **Preview filtering**: pass `--preview-filter "<regex[, ...]>"` to filter by display name or preview type identifier (e.g., `StatusRowView_Previews`).
- **One-shot build & render verification (`--no-watch`)**: pass `--no-watch` when you want the launcher to build, install, launch, wait until the host reports `"phase": "running"`, and exit immediately (ideal for automated CI/QA verification followed by `screenshot` + `read_file`).

### Pairing with Browser Mirror or Direct Visual Inspection
- **Interactive browser stream**: Start `serve-sim` for the same `<simulator-udid>` and open the URL via the `browser` subagent.
- **Fast headless visual check**: Call `screenshot` on `build-ios-apps_xcodebuildmcp` (or `xcrun simctl io <udid> screenshot /tmp/preview.png` with `BypassSandbox: true`) and inspect `/tmp/preview.png` directly with `read_file`.
- **App-target SwiftUI Previews (Xcode IDE open)**: If the preview lives inside an `.xcodeproj`/`.xcworkspace` app target rather than a Swift Package and Xcode.app is open, call `xcode_ide_list_tools` and `xcode_ide_call_tool` on `build-ios-apps_xcodebuildmcp` to render Xcode Canvas previews directly.

## Support Boundary
- Supports Swift Package-backed `#Preview` and `PreviewProvider` declarations exported by a regular library product (non-explicit-dynamic).
- Never edit the user's `.xcodeproj`, `.xcworkspace`, `Package.swift`, schemes, or build settings just to force preview support.

## Proof
- For preview QA, capture and inspect a Simulator or browser screenshot showing the rendered SwiftUI preview frame.
- For hot reload QA, cite the launcher's `hot reloaded package preview ... in pid <same-pid>` log line and capture the updated frame after editing.
