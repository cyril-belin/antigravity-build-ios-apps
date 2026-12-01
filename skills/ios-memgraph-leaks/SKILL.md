---
name: ios-memgraph-leaks
description: Capture and inspect iOS Simulator memory graphs (.memgraph) and retain cycles. Use when debugging leaked objects, retain cycles, memory growth, or proving before/after leak fixes.
---

# iOS Memgraph Leaks (Antigravity)

Use this skill to prove iOS memory leaks from a live Simulator process or an existing `.memgraph`. Pair it with `../ios-debugger-agent/SKILL.md` (`build-ios-apps_xcodebuildmcp`) when the task also needs Simulator build, install, launch, UI driving, logs, or screenshots.

## Core Workflow

1. Build, launch, and drive the exact flow that should release objects (using `build-ios-apps_xcodebuildmcp` tools: `build_run_sim`, `snapshot_ui`, `tap`, etc.).
2. Capture a `.memgraph` from the running Simulator process with `scripts/capture_sim_memgraph.sh` (`BypassSandbox: true` in `run_command` so `simctl spawn` and `leaks <pid>` can attach to the Simulator process).
3. Summarize leaks with `scripts/summarize_memgraph_leaks.py` (`BypassSandbox: false` works on `.memgraph` files in `/tmp`).
4. For each app-owned leaked type, inspect ownership with `leaks --traceTree=<address> <file.memgraph>` and grouped leak evidence.
5. Make the smallest root-cause patch, rebuild/relaunch, and recapture the exact same flow on the same Simulator when possible.
6. Report proof: before/after leak counts, disappeared root types, remaining leaks, memgraph paths, and test/build results.

Do not claim a leak fix from a smaller memgraph alone. A credible fix explains the ownership path that kept the object alive and shows that the same path or type disappears after the patch.

## Capture (`BypassSandbox: true`)

Prefer capturing from the Simulator already used for the reproduction. Resolve the Simulator UDID (`list_sims`) and app bundle identifier (`get_sim_app_path` + `get_app_bundle_id`), then capture the running app:

```bash
SKILL_DIR="$HOME/.gemini/config/plugins/build-ios-apps/skills/ios-memgraph-leaks"
SIM="<simulator-udid>"
BUNDLE_ID="<app.bundle.identifier>"
MEMGRAPH_DIR="$(mktemp -d "${TMPDIR:-/tmp}/agy-ios-memgraph.XXXXXX")"

"$SKILL_DIR/scripts/capture_sim_memgraph.sh" \
  --udid "$SIM" \
  --bundle-id "$BUNDLE_ID" \
  --out-dir "$MEMGRAPH_DIR"
```

Do not derive `SKILL_DIR` from the target app repo's `pwd`; the plugin lives in `~/.gemini/config/plugins/build-ios-apps/`. Store captures in a run-specific `/tmp` or scratch folder, never under `SKILL_DIR`.

If the process cannot be found, confirm the bundle identifier and run `xcrun simctl spawn "$SIM" launchctl list` (`BypassSandbox: true`) to inspect running labels.

## Summarize (`BypassSandbox: false`)

Summarize an existing `.memgraph`:

```bash
SKILL_DIR="$HOME/.gemini/config/plugins/build-ios-apps/skills/ios-memgraph-leaks"
python3 "$SKILL_DIR/scripts/summarize_memgraph_leaks.py" \
  /path/to/app.memgraph \
  --trace-limit 5 \
  --out /path/to/leak-summary.md
```

Use `--trace-limit` sparingly. Trace trees are useful root-cause evidence, but large memgraphs can produce noisy output. If a trace tree says `Found 0 roots referencing`, treat it as an unreachable/self-retained leak candidate and use the summary's grouped leak tree or `leaks --groupByType <file.memgraph>` to identify the retained fields and payload chain.

## Root Cause Rules

- Identify the first app-owned leaked type in the leak output or trace.
- Determine the intended lifetime: process, session, account, view, request, or task.
- Treat lazy or deferred allocation as a scope reduction, not a leak fix, unless the original eager allocation itself violated the intended lifetime.
- Prove retain-cycle claims with either a `traceTree` ownership path or an isolated reproduction.
- For unreachable/self-cycle leaks, `traceTree` may have no root path; use `leaks --groupByType` plus source verification to find the self-retaining edge.
- Do not claim success just because total leak count went down; prove the specific type or path disappeared.
- Separate real root-cause branches from candidate/noise branches.
- Prefer deleting the retaining edge (`[weak self]`, task cancellation, breaking delegate/closure cycles) over adding broad cleanup code.

## Report

A useful leak report includes:
- The exact flow and simulator/app build
- The `.memgraph` and summary markdown paths
- App-owned leaked types and counts
- At least one ownership path, or grouped leak tree evidence when the object is unreachable from roots
- The smallest proposed or applied retaining-edge fix
- Before/after evidence when a fix was made

If the memgraph shows only framework/runtime noise, state that clearly and recommend the next narrower capture rather than inventing an app leak.
