# Swiftdex UI Audit

Baseline audited on March 14, 2026 from the SwiftUI source in `Sources/Swiftdex`.
This report captures the pre-overhaul UI, so the line references below point to the baseline implementation rather than the redesigned files now in the workspace.

## Anti-Patterns Verdict

Fail. The current interface reads as AI-generated.

Specific tells:
- Purple-on-dark glassmorphism is the dominant aesthetic across the entire app (`Sources/Swiftdex/Theme/SwiftdexTheme.swift:3`, `Sources/Swiftdex/Components/GlassComponents.swift:4`).
- Nearly every screen is a stack of identical rounded cards with low-contrast inner cards (`Sources/Swiftdex/Features/Home/HomeView.swift:44`, `Sources/Swiftdex/Features/Threads/ThreadDetailView.swift:31`).
- The home screen uses the familiar hero-plus-metrics-plus-pill-actions pattern rather than a distinctive information hierarchy (`Sources/Swiftdex/Features/Home/HomeView.swift:44`).
- Typography relies almost entirely on rounded system fonts, which makes the product feel generic instead of intentional (`Sources/Swiftdex/Features/Home/HomeView.swift:49`, `Sources/Swiftdex/Features/Threads/ThreadDetailView.swift:68`).

## Executive Summary

- Total issues found: 12
- Severity split: 0 Critical, 5 High, 5 Medium, 2 Low
- Most important issues:
  1. The visual system is undifferentiated and strongly matches common AI-generated dark-glass patterns.
  2. Thread reading is hard because transcript items, plans, diffs, and tool output all compete with similar chrome.
  3. Buttons styled with `.plain` do not provide a dependable visible focus treatment.
  4. Hard-coded colors and repeated one-off surface values make theming brittle.
  5. Fixed-width sheets and dense control rows will degrade at narrower window sizes.
- Overall quality score: 54/100
- Recommended next steps:
  1. Replace the visual foundation first: palette, typography, surfaces, button hierarchy.
  2. Rebuild the transcript and composer around clearer information density and stronger sectioning.
  3. Normalize interactive states and focus visibility everywhere buttons or disclosure controls are used.

## Detailed Findings By Severity

### High-Severity Issues

1. **Location**: `Sources/Swiftdex/Theme/SwiftdexTheme.swift:3`, `Sources/Swiftdex/Components/GlassComponents.swift:4`
   **Severity**: High
   **Category**: Theming
   **Description**: The app uses a hard-coded purple/cyan dark palette with decorative glow fields and frosted panels as the global identity.
   **Impact**: The product looks interchangeable with AI-generated dashboards and does not build trust or brand memory.
   **WCAG/Standard**: N/A, product design anti-pattern from `frontend-design`
   **Recommendation**: Replace the base palette with a more deliberate neutral system and one restrained accent family. Remove decorative blur as the default container treatment.
   **Suggested command**: `/frontend-design`

2. **Location**: `Sources/Swiftdex/Features/Home/HomeView.swift:44`
   **Severity**: High
   **Category**: Responsive
   **Description**: The landing page is a vertical stack of hero, search, threads, projects, and archive cards with little compositional variation.
   **Impact**: The interface feels monotonous and forces scanning through repeated containers instead of giving quick visual entry points.
   **WCAG/Standard**: N/A
   **Recommendation**: Recompose the home screen with clearer section priority, asymmetric layout, and side-by-side content regions when space allows.
   **Suggested command**: `/frontend-design`

3. **Location**: `Sources/Swiftdex/Features/Threads/ThreadDetailView.swift:102`, `Sources/Swiftdex/Features/Threads/ThreadDetailView.swift:322`
   **Severity**: High
   **Category**: Accessibility
   **Description**: Transcript content is rendered as many visually similar cards, including user messages, assistant messages, reasoning, command output, plan deltas, and diffs.
   **Impact**: Users have to work too hard to identify message roles, action history, and current status, especially in longer threads.
   **WCAG/Standard**: WCAG 1.3.1 Info and Relationships, usability heuristic: recognition over recall
   **Recommendation**: Differentiate transcript item types with clearer grouping, stronger labeling, and lighter secondary surfaces instead of repeating the same full card treatment.
   **Suggested command**: `/polish`

4. **Location**: `Sources/Swiftdex/Features/Home/HomeView.swift:203`, `Sources/Swiftdex/Features/Threads/ThreadDetailView.swift:35`, `Sources/Swiftdex/Features/Projects/ProjectsBrowserView.swift:15`
   **Severity**: High
   **Category**: Accessibility
   **Description**: Most buttons use `.plain` without any custom focus state or visible keyboard treatment.
   **Impact**: Keyboard users may lose track of where focus is, especially in dense lists and tool-heavy transcript views.
   **WCAG/Standard**: WCAG 2.4.7 Focus Visible
   **Recommendation**: Introduce a shared button style with explicit hover, pressed, and focus visuals.
   **Suggested command**: `/harden`

5. **Location**: `Sources/Swiftdex/Components/NewThreadSheet.swift:41`, `Sources/Swiftdex/Features/Threads/ThreadDetailView.swift:220`
   **Severity**: High
   **Category**: Responsive
   **Description**: Sheets use fixed widths of `560` and `520`, and settings controls render as one horizontal row.
   **Impact**: Narrower window states will compress content awkwardly, clip long values, and reduce readability.
   **WCAG/Standard**: WCAG 1.4.10 Reflow
   **Recommendation**: Use max-width constraints with adaptive stacks and wrap or reflow controls when space tightens.
   **Suggested command**: `/normalize`

### Medium-Severity Issues

6. **Location**: `Sources/Swiftdex/Components/GlassComponents.swift:55`
   **Severity**: Medium
   **Category**: Performance
   **Description**: The primary container depends on `NSVisualEffectView` blur for nearly every panel.
   **Impact**: This is more GPU-expensive than necessary and adds visual softness where crisp hierarchy would be more effective.
   **WCAG/Standard**: N/A
   **Recommendation**: Use solid or lightly translucent surfaces for most panels and reserve heavier effects for deliberate emphasis only.
   **Suggested command**: `/optimize`

7. **Location**: `Sources/Swiftdex/Theme/SwiftdexTheme.swift:3`, `Sources/Swiftdex/Features/*`
   **Severity**: Medium
   **Category**: Theming
   **Description**: Colors are hard-coded into the theme with additional ad hoc `Color.white.opacity(...)` overlays scattered across screens.
   **Impact**: Theming is hard to evolve consistently and surface contrast varies unpredictably.
   **WCAG/Standard**: Design token best practice
   **Recommendation**: Expand the theme to include semantic roles for canvas, panel, panel-muted, text, quiet text, border, focus, danger, and accent fills.
   **Suggested command**: `/normalize`

8. **Location**: `Sources/Swiftdex/Features/Composer/ComposerView.swift:17`, `Sources/Swiftdex/Components/SettingsControls.swift:9`
   **Severity**: Medium
   **Category**: Accessibility
   **Description**: The composer lacks a visible placeholder strategy inside the editor and the settings menus are presented as a dense unlabeled horizontal control run.
   **Impact**: New users have less guidance on what to type and which controls matter before sending.
   **WCAG/Standard**: WCAG 3.3.2 Labels or Instructions
   **Recommendation**: Add inline guidance, stronger control labels, and better grouping of compose options.
   **Suggested command**: `/clarify`

9. **Location**: `Sources/Swiftdex/Features/Home/HomeView.swift:247`, `Sources/Swiftdex/Features/Projects/ProjectsBrowserView.swift:58`
   **Severity**: Medium
   **Category**: Responsive
   **Description**: Thread and project rows rely on single-line paths and compact metadata blocks.
   **Impact**: Long workspace paths and models will truncate heavily, which is common in real developer environments.
   **WCAG/Standard**: Robustness / text overflow handling
   **Recommendation**: Allow controlled wrapping, stronger secondary layout, and better path de-emphasis.
   **Suggested command**: `/harden`

10. **Location**: `Sources/Swiftdex/Features/Settings/SettingsView.swift:33`
    **Severity**: Medium
    **Category**: UX
    **Description**: Settings are presented as raw toggles and key-value rows without much grouping or explanation of consequences.
    **Impact**: The screen reads as a dump of preferences rather than a usable control surface.
    **WCAG/Standard**: N/A
    **Recommendation**: Group settings into clearer sections with supporting descriptions and stronger value emphasis.
    **Suggested command**: `/clarify`

### Low-Severity Issues

11. **Location**: `Sources/Swiftdex/App/RootView.swift:13`, `Sources/Swiftdex/Components/NewThreadSheet.swift:52`, `Sources/Swiftdex/Features/Threads/ThreadDetailView.swift:224`
    **Severity**: Low
    **Category**: Theming
    **Description**: Dark mode is forced at the root and inside sheets.
    **Impact**: The app cannot evolve toward a more deliberate appearance strategy or respect user system expectations.
    **WCAG/Standard**: Platform convention
    **Recommendation**: Remove hard-coded scheme forcing unless the product genuinely requires one locked mode.
    **Suggested command**: `/normalize`

12. **Location**: `Sources/Swiftdex/Features/Home/HomeView.swift:81`
    **Severity**: Low
    **Category**: Anti-pattern
    **Description**: The hero includes small metrics for model, sandbox, and thread count in the familiar startup-dashboard arrangement.
    **Impact**: It adds visual familiarity without meaningfully helping the first action.
    **WCAG/Standard**: N/A
    **Recommendation**: Replace metrics with more task-oriented summaries or current session context.
    **Suggested command**: `/distill`

## Patterns & Systemic Issues

- Hard-coded color and opacity values appear throughout almost every view instead of using semantic surface roles.
- `.plain` buttons are used widely without a standardized interaction treatment.
- Rounded-card stacking is the default answer to every layout problem, flattening hierarchy.
- Search, navigation, and content lists are not composed differently enough to make the app feel intentional.

## Positive Findings

- Search is brought to the foreground on launch, which supports the app’s primary retrieval workflow.
- Transcript output preserves text selection and progressive disclosure, which is appropriate for developer content.
- The app already centralizes some presentation primitives in `GlassComponents.swift`, making a systemic redesign practical.

## Recommendations By Priority

1. **Immediate**
   Replace the current theme and container system; standardize button focus states; restructure the thread detail hierarchy.
2. **Short-term**
   Recompose the home, project, and settings screens with clearer information architecture and adaptive layouts.
3. **Medium-term**
   Improve text overflow behavior, composer guidance, and transcript role differentiation.
4. **Long-term**
   Add deeper motion and state feedback once the visual system and hierarchy are stable.

## Suggested Commands For Fixes

- Use `/frontend-design` to replace the visual system and eliminate the AI-slop pattern cluster.
- Use `/normalize` to consolidate semantic tokens, sizing, and responsive control layouts.
- Use `/harden` to add stronger focus, overflow handling, and resilient interaction states.
- Use `/clarify` to improve settings and composer guidance.
- Use `/optimize` to remove overuse of blur and other decorative effects.
- Use `/polish` once the redesign lands to tighten spacing and transcript readability.
