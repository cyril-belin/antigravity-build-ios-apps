---
description: Native iOS, Swift, SwiftUI, Simulator, and XcodeBuildMCP guidelines for Antigravity workspaces.
trigger: glob
globs: "**/*.swift, **/*.xcodeproj/**, **/*.xcworkspace/**, **/Package.swift, **/*.xcconfig"
---

# iOS & SwiftUI Development Guidelines (`build-ios-apps`)

When building, refactoring, previewing, profiling, or debugging iOS and SwiftUI code in Antigravity:

## 1. Tooling & MCP Execution
- **Prefer `build-ios-apps_xcodebuildmcp` MCP tools** (via `call_mcp_tool` with `ServerName: "build-ios-apps_xcodebuildmcp"`) for discovering projects/schemes (`discover_projs`, `list_schemes`), managing Simulator sessions (`session_show_defaults`, `session_set_defaults`, `list_sims`, `boot_sim`), building and running (`build_sim`, `build_run_sim`, `test_sim`, `swift_package_build`, `swift_package_test`), inspecting and driving Simulator UI (`snapshot_ui`, `wait_for_ui`, `tap`, `type_text`, `batch`, `screenshot`), and live LLDB debugging (`debug_attach_sim`, `debug_breakpoint_add`, `debug_stack`, `debug_variables`, `debug_lldb_command`).
- **Session Defaults Rule**: Always call `session_show_defaults` before the first build/run/test tool call in a session, then configure `session_set_defaults` with `projectPath` or `workspacePath`, `scheme`, and `simulatorId` (or `simulatorName`).
- **UI Snapshot Rule**: `tap`, `type_text`, `long_press`, `swipe`, `drag`, and `batch` require an `elementRef` (e.g. `"e4"`) from the latest `snapshot_ui` or `wait_for_ui` response. Refresh `snapshot_ui` after navigation, scrolling, or modal presentation changes.
- **Terminal Sandbox Boundary (`run_command`)**: On macOS, `CoreSimulatorService` XPC (`xcrun simctl`), `xcodebuild` Simulator destinations or remote SwiftPM fetches, `leaks <pid>`, `serve-sim`, and `ettrace --simulator` cannot cross the Standard Sandbox XPC/network boundary. Run those specific commands with `BypassSandbox: true` (and `PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"` when invoking Homebrew tools), while keeping pure file inspection, Swift source edits, flamegraph JSON analysis, and existing `.memgraph` summarization inside the sandbox (`BypassSandbox: false`).

## 2. SwiftUI Architecture & Quality Defaults
- **MV-First Data Flow**: Prefer SwiftUI-native state (`@State`, `@Binding`, `@Observable`, `@Environment`, `.task`, `.task(id:)`) and domain services/models over boilerplate ViewModels unless the codebase already mandates MVVM.
- **Small, Stable Views**: Extract dedicated `View` structs rather than chaining large computed `some View` properties. Avoid root-level conditional branch swapping in `body` so view identity remains stable.
- **iOS 26+ Liquid Glass**: Prefer native `.glassEffect(...)`, `GlassEffectContainer`, and `.buttonStyle(.glass)` / `.buttonStyle(.glassProminent)` gated with `#available(iOS 26, *)` and clean Material fallbacks for earlier OS targets.
- **Verification**: Always verify compilation (`build_sim` or `swift_package_build`) after non-trivial SwiftUI, App Intents, or refactor changes before concluding.
