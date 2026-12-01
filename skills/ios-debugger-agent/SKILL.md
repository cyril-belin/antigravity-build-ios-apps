---
name: ios-debugger-agent
description: Build, run, inspect UI, capture runtime logs, and debug iOS apps with LLDB on Simulator using XcodeBuildMCP. Use when compiling an iOS project or Swift package, launching an app on Simulator, driving UI interactions, reading runtime logs, or debugging crashes and breakpoints.
---

# iOS Debugger Agent (Antigravity + XcodeBuildMCP)

## Overview
Use the `build-ios-apps_xcodebuildmcp` MCP server (via `call_mcp_tool` with `ServerName: "build-ios-apps_xcodebuildmcp"`) to discover projects and schemes, build and launch iOS apps on Simulator, inspect and automate UI elements, read runtime logs, and attach live LLDB debug sessions.

> **Schema lookup**: Lazy MCP tool schemas are stored at `<appDataDir>/mcp/build-ios-apps_xcodebuildmcp/<tool_name>.json`. Read a tool's `.json` schema file with `read_file` if you need exact parameter details.

## Core Workflow
Follow this sequence unless the user asks for a narrower action.

### 1) Inspect defaults, project, and simulators
- Always call `session_show_defaults` first (required by `XcodeBuildMCP` before the first build/run/test call in a session).
- If project/scheme are not yet known, call `discover_projs` and `list_schemes`.
- Call `list_sims` to inspect available simulators and check if one is already `Booted`.
  - If one is `Booted`, prefer its `simulatorId`.
  - If none are booted, either ask the user which device to use or select the best matching iPhone simulator (`build_run_sim` boots the configured simulator automatically when needed, or call `boot_sim` + `open_sim` explicitly when requested).

### 2) Set session defaults
- Call `session_set_defaults` with:
  - `projectPath` or `workspacePath` (whichever the repository uses)
  - `scheme` for the target app
  - `simulatorId` (or `simulatorName`)
  - Optional: `configuration: "Debug"`, `useLatestOS: true`, `bundleId`

### 3) Build + run (or compile / test)
- **Single-step build, install, and launch**: Call `build_run_sim`.
  - Runtime logs are captured automatically and the log file path is returned in the tool response — read that file with `read_file` to inspect console/OSLog output.
- **Compile-only check**: Call `build_sim` (note: `swift_package_build` runs `swift build` for the macOS host; for iOS-only Swift Packages that omit `.macOS(...)` or import `UIKit`, compile against Simulator via `build_sim` or `xcodebuild -scheme <PackageScheme> -destination 'generic/platform=iOS Simulator' build`).
- **Run unit/UI tests**: Call `test_sim` (or `swift_package_test`), and inspect coverage with `get_coverage_report` / `get_file_coverage` when needed.
- **If the build fails**: Inspect compiler errors carefully; fix code issues or retry with `preferXcodebuild: true` in `session_set_defaults` before attempting any UI interaction.
- **After a successful launch**: Verify the running screen by calling `snapshot_ui` or `screenshot` (inspect saved screenshot images visually with `read_file` when verifying layout or styling).
- **Launch already-built app**: Call `launch_app_sim` (also captures runtime logs automatically).
- **Resolve unknown bundle ID**:
  1) `get_sim_app_path`
  2) `get_app_bundle_id`

## UI Interaction & Automation (`rs/1` Snapshot Workflow)
Use these tools on `build-ios-apps_xcodebuildmcp` when asked to inspect or drive the running Simulator UI:

- **Snapshot UI first**: Call `snapshot_ui` (or `wait_for_ui` when waiting for async navigation/loading) to capture a semantic `rs/1` hierarchy with `elementRef` targets (e.g. `"e3"`, `"e8"`).
- **Tap**: Call `tap` with `{"elementRef": "<ref>"}` (only use refs that advertise the tap action). For multiple taps/toggles on the same screen without intermediate checks, use `batch`.
- **Type text**: Call `type_text` with `{"elementRef": "<ref>", "text": "...", "replaceExisting": true}`.
- **Scroll / Swipe / Drag / Gestures**: Use `swipe` (`withinElementRef`), `drag`, `long_press`, `gesture`, or `button` (hardware buttons).
- **Refresh rule**: Re-run `snapshot_ui` after navigation, scrolling, sheet presentation, or layout updates before using new `elementRef`s.
- **Screenshot & Video**: Call `screenshot` for visual confirmation or `record_sim_video` to record flows.
- **Simulator environment controls**: Use `set_sim_appearance` (light/dark mode), `set_sim_location` / `reset_sim_location`, `sim_statusbar`, `toggle_software_keyboard`, and `toggle_connect_hardware_keyboard`.

## Live LLDB Debugging
When diagnosing crashes, assertions, hangs, or unexpected runtime state:

1. **Attach**: Call `debug_attach_sim` (`bundleId`, `pid`, or `waitFor: true` for launch-time attach).
2. **Breakpoints**: Add/remove breakpoints with `debug_breakpoint_add` and `debug_breakpoint_remove`.
3. **Inspect state**: Inspect call stacks with `debug_stack`, local/frame variables with `debug_variables`, or evaluate expressions (`po`, `expr`, `thread backtrace all`) with `debug_lldb_command`.
4. **Control execution**: Resume with `debug_continue` and detach cleanly when done with `debug_detach`.

## Xcode IDE Bridge (Optional)
When Xcode.app is open with an active workspace, call `xcode_ide_list_tools` and `xcode_ide_call_tool` on `build-ios-apps_xcodebuildmcp` to access Xcode-IDE-only capabilities such as Xcode Canvas SwiftUI Preview image capture, Issue Navigator diagnostics, and live snippet execution.

## Antigravity Sandbox Notes (`run_command` Fallback)
- Prefer `build-ios-apps_xcodebuildmcp` MCP tools first — they run via the Language Server outside the terminal sandbox.
- If running `xcrun simctl` or `xcodebuild` directly via `run_command`, pass `BypassSandbox: true` because macOS `CoreSimulatorService` XPC is blocked inside the Standard Sandbox.

## Troubleshooting
- If a build fails unexpectedly under build-system defaults, set `preferXcodebuild: true` via `session_set_defaults` and retry.
- If the wrong app launches, verify `scheme` and `bundleId` via `list_schemes` and `get_app_bundle_id`.
- If an `elementRef` is stale or unhittable, call `snapshot_ui` again after waiting for animations/sheets to settle.
