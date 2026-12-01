<p align="center">
  <img src="./assets/logo.svg" alt="Build iOS Apps Logo" width="128" height="128" />
</p>

# Build iOS Apps — Native Google Antigravity Plugin

Native **Google Antigravity** plugin adapted from OpenAI's official [`build-ios-apps`](https://github.com/openai/plugins/tree/main/plugins/build-ios-apps) plugin (`v0.1.2`, MIT License).

Equips Antigravity with a complete, reusable iOS & SwiftUI engineering suite across all your Apple workspaces: Xcode & Simulator compilation, semantic UI automation, live LLDB debugging, SwiftUI Preview hot reloading, browser Simulator mirroring, CPU flamegraph profiling (`ETTrace` + `xcrun xctrace`), and `.memgraph` memory-leak root-cause proof.

---

## Installation

### Option 1 — Antigravity CLI (`agy`) *(Recommended)*
```bash
agy plugin install https://github.com/<your-username>/antigravity-build-ios-apps
```

### Option 2 — Direct Global Install (`git clone`)
```bash
git clone https://github.com/<your-username>/antigravity-build-ios-apps.git \
  ~/.gemini/config/plugins/build-ios-apps
```

### Option 3 — Release Archive (`.tar.gz`)
```bash
mkdir -p ~/.gemini/config/plugins/build-ios-apps
tar -xzf build-ios-apps-v0.1.2.tar.gz -C ~/.gemini/config/plugins/build-ios-apps
```

### Option 4 — Team / Repository-Scoped Install
Place the plugin directory inside `.agents/plugins/build-ios-apps/` in your iOS repository (or reference a shared path via `.agents/plugins.json`). Antigravity will load it automatically for every teammate who clones the project.

---

## System Prerequisites (macOS)

Install required and recommended macOS dependencies:

```bash
# Required: Xcode + Command Line Tools (already installed via App Store / xcodes)
xcode-select --install

# Required: Node.js + XcodeBuildMCP
brew install node
npm install -g xcodebuildmcp@latest

# Optional (recommended for browser Simulator streaming, ETTrace profiling & clean build logs)
npm install -g serve-sim@latest
brew install xcbeautify emergetools/homebrew-tap/ettrace
```

Verify your environment at any time with the bundled diagnostic script:

```bash
~/.gemini/config/plugins/build-ios-apps/scripts/doctor.sh
```

> **Note**: Even if `xcodebuildmcp` is not installed globally, [`scripts/run-xcodebuildmcp.sh`](./scripts/run-xcodebuildmcp.sh) automatically resolves Homebrew/Node version managers (`nvm`, `fnm`, `volta`, `mise`) and falls back to `npx -y xcodebuildmcp@latest mcp`.

---

## What's Included

### 1. MCP Server (`mcp_config.json` → `build-ios-apps_xcodebuildmcp`)
Launches **XcodeBuildMCP** (`v2.7.0+`) with 8 enabled workflow groups (**69 canonical tools** + 4 MCP resources):
- **`simulator` & `simulator-management`**: `discover_projs`, `list_schemes`, `show_build_settings`, `list_sims`, `boot_sim`, `open_sim`, `build_sim`, `build_run_sim` (automatic runtime OSLog capture), `test_sim`, `launch_app_sim`, `stop_app_sim`, `screenshot`, `record_sim_video`, `set_sim_appearance`, `set_sim_location`, `sim_statusbar`, `get_coverage_report`, `get_file_coverage`.
- **`ui-automation`**: Semantic `rs/1` runtime UI snapshots (`snapshot_ui`, `wait_for_ui`) with `elementRef`-targeted `tap`, `type_text`, `batch`, `swipe`, `drag`, `long_press`, `gesture`, `button`, `key_press`.
- **`debugging`**: Live LLDB sessions on Simulator (`debug_attach_sim`, `debug_breakpoint_add`, `debug_breakpoint_remove`, `debug_continue`, `debug_stack`, `debug_variables`, `debug_lldb_command`, `debug_detach`).
- **`swift-package`**: `swift_package_build`, `swift_package_test`, `swift_package_run`, `swift_package_stop`, `swift_package_clean`.
- **`project-scaffolding` & `device`**: `scaffold_ios_project`, `scaffold_macos_project`, and physical iOS device build/run/test tools.
- **`xcode-ide`**: Bridges to Xcode 26.3+/27+ native MCP (`xcode_ide_list_tools`, `xcode_ide_call_tool`) when Xcode.app is open for Xcode Canvas SwiftUI Previews and Issue Navigator diagnostics.

### 2. Custom Antigravity Subagents (`agents/`)
- **`ios_debugger_agent`** ([`agents/ios_debugger.md`](./agents/ios_debugger.md)): Autonomous Simulator build, UI inspection/automation, runtime log capture, and LLDB debugging specialist.
- **`ios_performance_profiler`** ([`agents/ios_performance_profiler.md`](./agents/ios_performance_profiler.md)): Autonomous SwiftUI performance auditor, CPU profiler (`ETTrace` & `xctrace`), and `.memgraph` retain-cycle investigator.

### 3. Contextual Rule (`rules/ios-swift-guidelines.md`)
Glob-triggered rule (`**/*.swift`, `**/*.xcodeproj/**`, `**/*.xcworkspace/**`, `**/Package.swift`, `**/*.xcconfig`) that activates **only** when working on Swift/Apple files (zero context overhead in non-iOS workspaces).

### 4. Skills (`skills/`) — 9 Skills, 7 Executable Scripts, 3 Swift Templates, 44 References
| Skill | Purpose | Bundled Scripts & References |
| :--- | :--- | :--- |
| `ios-debugger-agent` | Build, launch, automate UI (`snapshot_ui`), read logs, and debug with LLDB via `XcodeBuildMCP` | Native `XcodeBuildMCP` v2.7+ workflow |
| `ios-simulator-browser` | Stream Simulator to Antigravity's browser (`serve-sim` + `browser` subagent) & hot-reload SwiftPM `#Preview`s | `swiftui-preview-browser.mjs` (`--no-watch` + live watch), `xcode-project.mjs`, 3 Swift host templates |
| `ios-ettrace-performance` | Symbolicated Simulator CPU/latency flamegraphs (`ETTrace`) & `xcrun xctrace` profiling | `collect_ios_dsyms.sh`, `analyze_flamegraph_json.py`, `run_ettrace_pty.py` |
| `ios-memgraph-leaks` | Capture live Simulator `.memgraph`s and prove retain-cycle root causes | `capture_sim_memgraph.sh`, `summarize_memgraph_leaks.py` |
| `ios-app-intents` | Design `AppIntent`, `AppEntity`, `EntityQuery`, and `AppShortcutsProvider` | 4 reference guides |
| `swiftui-liquid-glass` | Implement and audit iOS 26+ Liquid Glass UI (`glassEffect`, `GlassEffectContainer`) | `references/liquid-glass.md` |
| `swiftui-performance-audit` | Code-first SwiftUI runtime performance audit & Instruments intake | 7 Apple/WWDC reference guides + report template |
| `swiftui-ui-patterns` | Idiomatic SwiftUI component architecture, navigation, async state, and previews | 30 component & cross-cutting reference guides |
| `swiftui-view-refactor` | Refactor large SwiftUI views into clean MV-first subview hierarchies | `references/mv-patterns.md` |

---

## License & Attribution

Licensed under the **MIT License** — see [`LICENSE`](./LICENSE).

- Original `build-ios-apps` skills, references, templates, and scripts copyright (c) **OpenAI** ([`openai/plugins`](https://github.com/openai/plugins/tree/main/plugins/build-ios-apps)).
- Adapted natively for **Google Antigravity** (`plugin.json`, `mcp_config.json`, `XcodeBuildMCP` v2.7+ workflows, PTY runner, custom subagents, contextual glob rule, custom SVG logo, and diagnostic tooling).
