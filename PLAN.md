# Swiftdex Plan

## Product Summary

Swiftdex is a macOS-native Swift app with a centered Raycast-style launcher and a glass-heavy visual system for driving Codex through the Codex app server over `stdio`.

The app should:

- launch into a compact centered command palette window
- start new "quick chat" threads rooted at `~/.swiftdex`
- browse/search projects, then open threads for a selected project
- search all threads directly from the home screen
- open full thread views with true streaming output
- let the user configure model, reasoning effort, and sandbox mode
- respect effective Codex configuration from `~/.codex/config.toml`
- load existing threads already present on the machine
- support file and image attachments
- stream assistant messages, reasoning, tool calls, command output, plans, and diffs live
- allow reasoning/tool-call sections to be collapsed or always expanded via a preference

V1 explicitly excludes skills UI and MCP UI.

## Docs-Driven Constraints

The official Codex app server docs and generated local protocol artifacts support this architecture directly:

- Transport: `stdio://` is the default transport for `codex app-server`; `ws://` exists but is experimental. Swiftdex should use `stdio` only.
- Protocol shape: JSON-RPC over newline-delimited JSON messages, starting with `initialize`.
- Thread lifecycle: `thread/start`, `thread/list`, `thread/read`, `thread/resume`, `thread/fork`, `thread/archive`, `thread/unarchive`, `thread/name/set`.
- Turn lifecycle: `turn/start`, `turn/steer`, `turn/interrupt`.
- Config/model discovery: `config/read`, `configRequirements/read`, `model/list`.
- Streaming notifications: `thread/started`, `turn/started`, `item/started`, `item/completed`, `item/agentMessage/delta`, `item/reasoning/textDelta`, `item/reasoningSummary/partAdded`, `item/reasoningSummary/textDelta`, `item/commandExecution/outputDelta`, `turn/planUpdated`, `turn/diffUpdated`, `turn/completed`, `thread/statusChanged`, `thread/tokenUsage/updated`.
- Attachments: turn input supports `text`, `image`, `localImage`, and `mention`.
- Thread hydration: `thread/read` with `includeTurns: true` returns turns and items for existing sessions.

Implication: Swiftdex should not parse `~/.codex/sessions` directly for the main path. The app server already exposes the thread inventory and thread contents. Disk parsing should be treated as a last-resort recovery path, not the primary design.

## Local Environment Notes

Observed locally on this machine:

- Codex CLI version: `0.114.0`
- App server transport default: `stdio://`
- `~/.codex/config.toml` already defines defaults such as model, reasoning effort/summary, sandbox mode, approval policy, trusted projects, and profile entries
- `~/.codex/sessions`, `~/.codex/archived_sessions`, and `session_index.jsonl` already exist, so "load all existing threads" is a real requirement, not a theoretical one

## V1 Scope

### In

- centered launcher window
- global home search across threads and projects
- quick chat rooted at `~/.swiftdex`
- project picker
- project-specific thread list
- all-thread search
- thread view with live streaming
- file attachment and image attachment
- per-thread/per-turn model, reasoning effort, reasoning summary, sandbox mode controls
- reasoning and tool call accordions with user preference for default expansion
- archive/unarchive, rename, interrupt, and steer
- graceful rendering of command execution and file changes

### Out

- MCP management, MCP approvals, MCP auth, MCP tool browsing
- skills discovery/install/configuration
- voice/realtime audio
- theme switching
- plugin marketplace
- account/login management UI unless required for bootstrap

## Product Flows

### 1. Launcher / Home

Initial centered window, approximately Raycast-like:

- search field focused on launch
- primary actions:
  - `New Quick Chat`
  - `Browse Projects`
  - `Search Threads`
- fast results below the search field:
  - recent threads
  - recent projects
  - matching projects
  - matching threads

Keyboard-first behavior:

- arrow navigation
- enter to open
- `cmd+n` quick chat
- `cmd+k` focus search
- `esc` closes panel or navigates back

### 2. Quick Chat

Creates or reuses `~/.swiftdex`, then starts a new thread with:

- `cwd = ~/.swiftdex`
- inherited config defaults from Codex
- optional inline overrides selected in UI

Quick chat threads are persisted, not ephemeral, so they become searchable later.

### 3. Project Browser

Project sources:

- trusted project paths from effective Codex config
- recent thread `cwd` values
- optional filesystem browse fallback via native directory picker

Behavior:

- fuzzy search over project name/path
- selecting a project opens its thread list
- allow "start new thread in this project"

### 4. Thread Search

Backed by:

- paginated `thread/list`
- client-side indexing over name, preview, cwd, and timestamps
- server-side `searchTerm` where useful for title filtering

Need two views:

- all threads
- project-scoped threads filtered by exact `cwd`

### 5. Thread View

Core layout:

- top bar with thread name, cwd, model, effort, sandbox, status
- scrollable transcript
- composer with text input, file/image attach, send, interrupt
- optional side drawer or inline metadata for diff/plan/token usage

Transcript item rendering:

- user message
- assistant message
- reasoning block
- plan block
- command execution block
- file change block
- web search block
- image view / generated image block

## App Architecture

### 1. Native Shell

Use SwiftUI for most UI, with AppKit where needed:

- `NSPanel` or custom `NSWindow` wrapper for a floating centered launcher
- vibrancy/material background via `NSVisualEffectView`
- SwiftUI views embedded inside AppKit window chrome
- menu bar or global shortcut can come later; not required for v1 launch behavior

Reasoning: pure SwiftUI window management is not enough for a Raycast-style centered floating panel with tight macOS behavior control.

### 2. Process + Protocol Layer

Create a dedicated app-server bridge:

- `CodexServerProcess`
  - launches `codex app-server --listen stdio://`
  - owns `Process`, `Pipe`, lifecycle, restart, exit handling
- `JSONRPCTransport`
  - line-buffered stdin/stdout writer/reader
  - request id generation
  - pending request tracking
  - notification fanout
- `AppServerClient`
  - typed methods for initialize/thread/turn/config/model calls
  - async streams for notifications

Critical requirement:

- stdout must be parsed incrementally and losslessly
- no polling model
- every server notification should be forwarded into app state immediately

### 3. State Layer

Use a small observable store split by concern:

- `SessionStore`
  - app-server process state
  - initialization state
  - account/config/model caches
- `ThreadIndexStore`
  - paginated thread inventory
  - search index
  - project-to-thread mapping
- `ThreadStore`
  - loaded thread details
  - turn/item maps keyed by thread id / turn id / item id
  - merge logic for deltas
- `ComposerStore`
  - draft text
  - attachments
  - selected thread settings overrides
- `PreferencesStore`
  - default accordion behavior
  - transcript presentation options
  - UI density choices

### 4. Streaming Merge Model

This is the most important technical area.

Swiftdex should treat the transcript as an event-sourced UI:

- `item/started` creates a placeholder item
- delta notifications append text to that item
- `item/completed` finalizes structure and status
- `turn/planUpdated` updates a plan panel or inline plan block
- `turn/diffUpdated` updates a live diff summary
- `turn/completed` marks turn terminal state

Recommended internal model:

- dictionary of `ThreadRecord`
- each thread contains ordered `TurnRecord`s
- each turn contains ordered `ItemRecord`s
- each item is mutable until completed
- item ordering is determined by first-seen stream order plus final reconciliation from completed payloads

Do not wait for `turn/completed` to render. The UI should update token by token / delta by delta.

### 5. Config Strategy

On app startup:

1. start app server
2. send `initialize`
3. call `config/read` with `includeLayers: true`
4. call `model/list`
5. call `thread/list`

Config behavior:

- use effective Codex config as the base state
- show inherited values in controls
- apply user-selected per-thread overrides via `thread/start`
- apply per-turn overrides via `turn/start`
- seed the initial reasoning visibility preference from Codex config when available, especially `hide_agent_reasoning` and `show_raw_agent_reasoning`

Important nuance:

- the app should respect `~/.codex/config.toml`
- app-only presentation preferences should live separately in `UserDefaults` or an app plist, not in Codex config

### 6. Project Discovery Strategy

Primary source of truth:

- trusted project entries from effective config
- thread `cwd` values from existing sessions

Fallback:

- native folder picker for arbitrary projects

For v1, avoid building a full filesystem crawler. It is unnecessary and will make launch/search behavior worse.

### 7. Attachment Strategy

Use protocol-native input types:

- plain message text as `type: text`
- image attachment as `type: localImage`
- file attachment as `type: mention`

Composer behavior:

- drag and drop into composer
- paperclip opens native file picker
- thumbnail chips for images
- path chips for file mentions

For v1, keep attachment semantics explicit instead of inventing a custom asset pipeline.

### 8. Reasoning / Tool Call UX

Reasoning:

- render reasoning as its own transcript card
- support two subareas:
  - summary
  - full/raw reasoning text when present
- per-user preference:
  - collapsed by default
  - expanded by default
- initial default should follow Codex config when present, then become an app preference

Tool calls / commands / file changes:

- each item gets a glass card with status badge
- default collapsed or expanded follows the same preference family, but reasoning and tools should be independently configurable if easy
- command output streams live inside a monospace region
- file changes can expose a compact diff preview using `turn/diffUpdated`

Because v1 excludes MCP UI, if an MCP item appears from an externally configured thread:

- render it read-only in transcript if present in history
- do not expose MCP management surfaces
- if an MCP server request reaches the client, show a clear unsupported state rather than silently hanging

### 9. Visual Direction

Base theme should be derived from `/Users/mishca/scripts/purple-rain`.

Suggested semantic palette:

- background: `#1A0533`
- deep surface: `#120228`
- panel surface: `#150330`
- elevated input surface: `#1D0740`
- border: `#2A0D4A`
- accent: `#B44DFF`
- accent hot: `#FF59D6`
- info: `#59B8FF`
- success: `#00FF87`
- warning: `#FFDA45`
- muted lavender: `#A78BFA`
- primary text: `#E8E0F0`

UI style:

- glass blur over deep purple atmospheric background
- bright accent edge lighting, not flat purple rectangles
- restrained motion: fade/slide on panel open, staggered transcript inserts, smooth accordion transitions
- generous corner radius and subtle inner strokes
- strong keyboard focus ring in accent purple

## Build Plan

### Phase 1. Protocol Spike

Goal: prove `stdio` app-server control from a native macOS process.

Deliverables:

- launch `codex app-server`
- send `initialize`
- call `config/read`, `model/list`, `thread/list`
- open a thread via `thread/read`
- start a turn and render streamed deltas in a debug view

Exit criteria:

- no WebSocket usage
- reliable request/response correlation
- reliable notification parsing under streaming load

### Phase 2. App Shell + Launcher

Goal: Raycast-like centered panel with home navigation.

Deliverables:

- custom floating window
- home search
- quick chat action
- project browser
- all-thread search entry point

Exit criteria:

- polished keyboard-first navigation
- instant open/close

### Phase 3. Thread Index + Search

Goal: usable inventory of existing machine threads.

Deliverables:

- paginated thread sync from `thread/list`
- project grouping by cwd
- client-side search index
- archived/unarchived segregation

Exit criteria:

- existing threads appear without direct session-file parsing
- search is fast on a realistic local history set

### Phase 4. Thread View + Composer

Goal: full transcript and send flow.

Deliverables:

- `thread/read(includeTurns: true)` hydration
- transcript rendering
- composer with text/file/image attach
- `turn/start`
- interrupt and steer

Exit criteria:

- can start new chat, resume old chat, and continue both

### Phase 5. Streaming Fidelity

Goal: make the UI feel native and live.

Deliverables:

- live assistant token streaming
- live reasoning streaming
- live command output streaming
- live plan/diff updates
- stable incremental scroll behavior

Exit criteria:

- no "flash replace" of whole transcript sections
- item cards update in place

### Phase 6. Preferences + Polish

Goal: usable v1.

Deliverables:

- reasoning/tool accordion default preference
- empty/loading/error states
- restart-on-crash for app server
- first-run bootstrap for missing `~/.swiftdex`
- visual polish using purple-rain palette

Exit criteria:

- visually coherent
- stable on repeated open/close and multi-thread usage

## Technical Risks

### 1. Streaming complexity

The protocol emits multiple item types and delta streams. If the merge model is weak, the transcript will flicker or reorder incorrectly.

Mitigation:

- event-sourced store
- per-item mutable buffers
- deterministic ordering rules

### 2. Config/UI mismatch

Codex config has layered defaults and project scoping. A naive UI can show the wrong effective values.

Mitigation:

- always source initial values from `config/read`
- pass `cwd` when effective project config matters

### 3. Unsupported server requests

Even without MCP UI, server-side config may still generate MCP-related requests.

Mitigation:

- explicitly handle unsupported server request methods with visible failure states
- keep v1 surfaces intentionally narrow

### 4. Large local history

This machine already has substantial Codex state. Thread loading/search can become slow if hydration is too aggressive.

Mitigation:

- use `thread/list` for summaries
- only call `thread/read(includeTurns: true)` on open
- cache search metadata separately from full transcript payloads

## Recommended Initial File Structure

```text
swiftdex/
  PLAN.md
  Swiftdex.xcodeproj
  Swiftdex/
    App/
    Windowing/
    Theme/
    Protocol/
    AppServer/
    Models/
    Stores/
    Features/
      Home/
      Projects/
      Threads/
      Composer/
      Settings/
    Components/
    Utilities/
```

## First Implementation Target

Build Phase 1 before touching final UI polish:

- create the macOS app shell
- spawn `codex app-server` over `stdio`
- prove `initialize`, `config/read`, `model/list`, `thread/list`
- render a debug transcript stream for one thread

If this layer is solid, the rest is standard product work. If it is not solid, the glass UI will just hide a brittle core.

## Sources

- Codex app server docs: https://developers.openai.com/codex/app-server/
- Local CLI help from `codex-cli 0.114.0`
- Local protocol artifacts from `codex app-server generate-json-schema --experimental`
- Local protocol artifacts from `codex app-server generate-ts --experimental`
