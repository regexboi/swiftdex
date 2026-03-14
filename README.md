# Swiftdex

Swiftdex is a macOS-native SwiftUI/AppKit launcher for Codex over `codex app-server --listen stdio://`.

Current implementation includes:

- centered glass launcher shell
- home search across existing threads and discovered projects
- quick chat rooted at `~/.swiftdex`
- project-scoped thread browsing
- thread hydration through `thread/read(includeTurns: true)`
- live transcript merging for assistant text, reasoning, command output, plans, diffs, and token usage
- composer controls for model, reasoning effort, summary mode, sandbox mode, files, and local images
- archive, unarchive, rename, and interrupt actions

## Build

If you have full Xcode installed, build with the Xcode toolchain:

```bash
TOOLCHAINS=XcodeDefault xcrun swift build
```

If your default Swift toolchain still hits the linker mismatch around `-no_warn_duplicate_libraries`, use the local wrapper:

```bash
./scripts/build-swiftdex.sh
```

That script prefers the Xcode toolchain and only falls back to a manual link step if the local linker mismatch still appears.

## Run

```bash
./scripts/run-swiftdex.sh
```
