# Add OpenCode Tab to AI Stat Widget

## TL;DR

> **Quick Summary**: Add a 5th tab "OpenCode" to the AI Stat KDE Plasma widget, reading session/token data from OpenCode's SQLite database (`~/.local/share/opencode/opencode.db`), with tachometer, charts, model breakdown, and session list.
> 
> **Deliverables**:
> - `opencode_stats.py` — Python backend script reading SQLite DB
> - `OpenCodeTab.qml` — Full tab UI component
> - `main.qml` modifications — state properties, data wiring, I/O polling, tab registration
> - Config entries — `enableOpenCode` toggle in settings
> 
> **Estimated Effort**: Medium
> **Parallel Execution**: YES - 2 waves
> **Critical Path**: Task 1 → Task 2 → Task 3 → Task 4 → F1-F4

---

## Context

### Original Request
User wants to add OpenCode monitoring to the existing AI Stat widget that already tracks Claude Code, Gemini CLI, Antigravity, and Gemini API.

### Interview Summary
**Key Discussions**:
- OpenCode stores data in SQLite DB (`~/.local/share/opencode/opencode.db`)
- Message data contains tokens (input, output, cache.read, cache.write), modelID, providerID, cost
- Multiple providers: anthropic, opencode, nvidia, github-copilot, openrouter, google
- 12+ models across 6 providers — unique multi-provider aspect

**Research Findings**:
- DB schema: `session` (id, title, time_created, time_updated) + `message` (id, session_id, time_created, data JSON)
- Real data: ~13.5M input tokens today, 251 messages, 12 distinct models
- 7.4% of assistant messages have NULL tokens — must handle gracefully
- Cost field is always $0.00 — no cost UI needed
- Session hierarchy exists (parent_id) — filter to top-level only

### Metis Review
**Identified Gaps** (addressed):
- **No quotas/limits**: OpenCode has NO rate limits → use Tachometer + StatCards instead of DualQuotaRing
- **Cost always zero**: No cost UI
- **NULL tokens**: 7.4% of messages lack token data → defensive guards
- **Session hierarchy**: Filter `parent_id IS NULL` for recent sessions
- **Self-detection**: Filter out `opencode_stats` from pgrep results
- **DB locking**: Use read-only mode + busy_timeout

---

## Work Objectives

### Core Objective
Add a complete OpenCode monitoring tab to AI Stat, following existing patterns (closest: GeminiCliTab), with Python backend, QML tab UI, data wiring, and configuration toggle.

### Concrete Deliverables
- `ai-stat/contents/code/opencode_stats.py` — Python script outputting JSON
- `ai-stat/contents/ui/tabs/OpenCodeTab.qml` — Tab UI component
- Modified `ai-stat/contents/ui/main.qml` — State, wiring, polling, tab
- Modified `ai-stat/contents/config/main.xml` — Config entry
- Modified `ai-stat/contents/ui/configGeneral.qml` — Config checkbox

### Definition of Done
- [ ] `python3 opencode_stats.py | python3 -m json.tool` exits 0
- [ ] OpenCode tab visible in plasmoidviewer with data populated
- [ ] I/O tachometer responds to OpenCode process activity
- [ ] Config toggle shows/hides tab and enables/disables data fetching
- [ ] All 4 existing tabs (Claude, Gemini CLI, Antigravity, Gemini API) still work

### Must Have
- Token aggregation: today/week/month/total with input, output, cache_read, cache_write
- Model breakdown with provider info shown as subtitle
- Recent sessions list (top-level only, max 8)
- Daily chart (8 days) and hourly chart (12h, 5-min buckets)
- Throughput rates (5m and 30m windows)
- Active process detection via pgrep
- I/O polling via /proc/pid/io for tachometer
- Config toggle `enableOpenCode` (default: true)

### Must NOT Have (Guardrails)
- **NO cost UI** — cost is always $0.00
- **NO DualQuotaRing** — OpenCode has no rate limits; use Tachometer + StatCards
- **NO session hierarchy/tree** — flat list, filter parent_id IS NULL
- **NO per-provider dashboards/filters** — flat model list with provider in subtitle
- **NO part table usage** — message-level tokens only
- **NO external dependencies** — stdlib sqlite3 only
- **NO formatters.js modifications** — existing formatters work for OpenCode
- **NO emoji** in QML files
- **NO metadata.json changes** — config goes in main.xml only

---

## Verification Strategy

> **ZERO HUMAN INTERVENTION** — ALL verification is agent-executed.

### Test Decision
- **Infrastructure exists**: NO (KDE widget — no unit test framework)
- **Automated tests**: None (QML widget project)
- **Framework**: N/A

### QA Policy
Every task includes agent-executed QA scenarios.
Evidence saved to `.sisyphus/evidence/task-{N}-{scenario-slug}.{ext}`.

- **Python script**: Bash — run script, validate JSON output, test edge cases
- **QML**: Bash — `plasmoidviewer -a ai-stat 2>&1` + grep for errors
- **Config**: Bash — verify XML validity

---

## Execution Strategy

### Parallel Execution Waves

```
Wave 1 (Start Immediately — independent tasks):
├── Task 1: opencode_stats.py backend script [deep]
├── Task 2: Config infrastructure (main.xml + configGeneral.qml) [quick]

Wave 2 (After Wave 1 — depends on script output shape):
├── Task 3: main.qml state + wiring + I/O polling + tab [deep]
├── Task 4: OpenCodeTab.qml tab UI [deep]

Wave FINAL (After ALL tasks):
├── Task F1: Plan compliance audit (oracle)
├── Task F2: Code quality review (unspecified-high)
├── Task F3: Real manual QA (unspecified-high)
└── Task F4: Scope fidelity check (deep)
-> Present results -> Get explicit user okay

Critical Path: Task 1 → Task 3 → Task 4 → F1-F4 → user okay
Parallel Speedup: ~40% faster than sequential
Max Concurrent: 2 (Wave 1)
```

### Dependency Matrix

| Task | Depends On | Blocks |
|------|-----------|--------|
| 1 | — | 3, 4 |
| 2 | — | 3 |
| 3 | 1, 2 | 4 |
| 4 | 3 | F1-F4 |

### Agent Dispatch Summary

- **Wave 1**: 2 tasks — T1 → `deep`, T2 → `quick`
- **Wave 2**: 2 tasks — T3 → `deep`, T4 → `deep`
- **FINAL**: 4 tasks — F1 → `oracle`, F2 → `unspecified-high`, F3 → `unspecified-high`, F4 → `deep`

---

## TODOs

- [x] 1. Create `opencode_stats.py` — Python backend reading SQLite DB

  **What to do**:
  - Create `ai-stat/contents/code/opencode_stats.py`
  - Use `sqlite3` stdlib, open DB read-only: `sqlite3.connect('file:' + db_path + '?mode=ro', uri=True)`
  - Set `PRAGMA busy_timeout=1000` and `PRAGMA journal_mode=WAL`
  - Query assistant messages with tokens: `SELECT time_created, data FROM message WHERE json_extract(data,'$.role')='assistant' AND json_extract(data,'$.tokens.total') > 0 ORDER BY time_created`
  - Parse `data` JSON for each message: extract `tokens.input`, `tokens.output`, `tokens.cache.read`, `tokens.cache.write`, `modelID`, `providerID`
  - Aggregate into today/week/month/total buckets (use local midnight for day boundaries, same as `gemini_local_stats.py`)
  - Build `daily_token_map` (8 days) and `fine_token_map` (12h, 5-min buckets) — exact same format as `gemini_local_stats.py`
  - Calculate throughput rates: `rate_output_5m`, `rate_output_30m`, `rate_all_5m`, `rate_all_30m` using same `calc_rate()` algorithm
  - Aggregate per-model usage: `{modelID: {input, output, provider: providerID}}`
  - Recent sessions: `SELECT s.id, s.title, s.time_created, s.time_updated FROM session s WHERE s.parent_id IS NULL ORDER BY s.time_updated DESC LIMIT 8` — for each, aggregate tokens from messages
  - Active process detection: `pgrep -af opencode`, filter out `opencode_stats`, extract PIDs, verify `/proc/PID` exists, collect child PIDs via `pgrep -P`
  - Handle edge cases: missing DB file (output empty JSON), NULL tokens (skip message), empty DB (all zeros)
  - Output JSON structure:
    ```json
    {
      "sessions": {"active": 0, "total": N},
      "tokens": {
        "today": {"input": 0, "output": 0, "cache_read": 0, "cache_write": 0},
        "week": {...}, "month": {...}, "total": {...}
      },
      "throughput": {"rate_output_5m": 0, "rate_output_30m": 0, "rate_all_5m": 0, "rate_all_30m": 0},
      "daily_tokens": [{"day": "2026-03-30", "input": 0, "output": 0}, ...],
      "fine_tokens": [{"t": "10:00", "input": 0, "output": 0}, ...],
      "recent_sessions": [{"id": "...", "title": "...", "tokens": 0, "input": 0, "output": 0, "model": "...", "provider": "...", "duration_min": 0}],
      "models_used": {"claude-sonnet-4-6": {"input": 0, "output": 0, "provider": "anthropic"}, ...},
      "active_sessions": [{"pid": 123, "pids": [123, 456]}]
    }
    ```

  **Must NOT do**:
  - Do NOT use sqlalchemy or any external dependency
  - Do NOT write to the DB — read-only mode
  - Do NOT include cost fields (always $0)
  - Do NOT use the `part` table — message-level tokens only
  - Do NOT include subagent sessions (parent_id != NULL) in recent_sessions

  **Recommended Agent Profile**:
  - **Category**: `deep`
    - Reason: Complex script with SQLite queries, JSON parsing, time bucketing, edge case handling. Benefits from Opus-level reasoning.
  - **Skills**: [`kde-plasma-widget-dev`]
    - `kde-plasma-widget-dev`: Contains patterns for how other scripts output JSON for the widget

  **Parallelization**:
  - **Can Run In Parallel**: YES
  - **Parallel Group**: Wave 1 (with Task 2)
  - **Blocks**: Tasks 3, 4
  - **Blocked By**: None (can start immediately)

  **References**:

  **Pattern References** (existing code to follow):
  - `ai-stat/contents/code/gemini_local_stats.py` — Closest analogue: same structure (accumulators, daily/fine chart building, throughput calc, active process detection, JSON output). Copy this pattern.
  - `ai-stat/contents/code/local_stats.py:537-561` — Throughput `calc_rate()` function — use same algorithm

  **API/Type References**:
  - DB path: `~/.local/share/opencode/opencode.db`
  - DB schema: `session` (id TEXT PK, title TEXT, parent_id TEXT, time_created INT ms, time_updated INT ms), `message` (id TEXT PK, session_id TEXT, time_created INT ms, data TEXT JSON)
  - Message JSON structure: `{"role":"assistant","modelID":"claude-sonnet-4-6","providerID":"anthropic","cost":0,"tokens":{"total":75471,"input":37623,"output":226,"reasoning":0,"cache":{"write":1762,"read":35860}},"time":{"created":1774893291625,"completed":1774893296719}}`
  - Known models: nemotron-3-super-free (opencode), claude-sonnet-4-6 (anthropic), claude-opus-4-6 (anthropic), kimi-k2.5-free (opencode), grok-code-fast-1 (github-copilot), big-pickle (opencode), mimo-v2-flash-free (opencode), glm5 (nvidia)

  **Acceptance Criteria**:

  **QA Scenarios (MANDATORY):**

  ```
  Scenario: Valid JSON output with real data
    Tool: Bash
    Preconditions: opencode.db exists at ~/.local/share/opencode/opencode.db
    Steps:
      1. Run: python3 ai-stat/contents/code/opencode_stats.py | python3 -m json.tool
      2. Assert exit code is 0
      3. Parse JSON and verify keys: sessions, tokens, throughput, daily_tokens, fine_tokens, recent_sessions, models_used, active_sessions
      4. Assert tokens.today.input > 0 (we know there's data today)
      5. Assert len(daily_tokens) == 8
      6. Assert len(models_used) >= 1
    Expected Result: Valid JSON with non-zero token values
    Failure Indicators: Non-zero exit code, missing keys, all-zero values when data exists
    Evidence: .sisyphus/evidence/task-1-valid-json.txt

  Scenario: Missing database file
    Tool: Bash
    Preconditions: Rename DB temporarily
    Steps:
      1. Run: mv ~/.local/share/opencode/opencode.db ~/.local/share/opencode/opencode.db.bak
      2. Run: python3 ai-stat/contents/code/opencode_stats.py | python3 -m json.tool
      3. Assert exit code is 0
      4. Assert tokens.today.input == 0
      5. Run: mv ~/.local/share/opencode/opencode.db.bak ~/.local/share/opencode/opencode.db
    Expected Result: Valid JSON with all-zero values, no crash
    Failure Indicators: Script crashes, non-JSON output
    Evidence: .sisyphus/evidence/task-1-missing-db.txt

  Scenario: Performance under 2 seconds
    Tool: Bash
    Steps:
      1. Run: time python3 ai-stat/contents/code/opencode_stats.py > /dev/null
      2. Assert real time < 2.0s
    Expected Result: Completes in under 2 seconds
    Evidence: .sisyphus/evidence/task-1-performance.txt
  ```

  **Commit**: YES
  - Message: `feat(opencode): add backend stats script reading SQLite DB`
  - Files: `ai-stat/contents/code/opencode_stats.py`
  - Pre-commit: `python3 ai-stat/contents/code/opencode_stats.py | python3 -m json.tool`

- [x] 2. Add `enableOpenCode` config infrastructure

  **What to do**:
  - Edit `ai-stat/contents/config/main.xml`: add `<entry name="enableOpenCode" type="Bool"><default>true</default></entry>` inside `<group name="General">`, after the `enableGeminiApi` entry
  - Edit `ai-stat/contents/ui/configGeneral.qml`:
    - Add `property alias cfg_enableOpenCode: enableOpenCodeCheck.checked` with other aliases
    - Add checkbox after `enableAntigravityCheck`:
      ```qml
      QQC2.CheckBox {
          id: enableOpenCodeCheck
          Kirigami.FormData.label: i18n("OpenCode:")
          text: i18n("Monitor ~/.local/share/opencode/ usage")
      }
      ```

  **Must NOT do**:
  - Do NOT modify metadata.json
  - Do NOT add any other config entries beyond enableOpenCode

  **Recommended Agent Profile**:
  - **Category**: `quick`
    - Reason: Two small edits to existing files, well-defined pattern
  - **Skills**: [`kde-plasma-widget-dev`]

  **Parallelization**:
  - **Can Run In Parallel**: YES
  - **Parallel Group**: Wave 1 (with Task 1)
  - **Blocks**: Task 3
  - **Blocked By**: None

  **References**:
  - `ai-stat/contents/config/main.xml:28-39` — Existing enableX entries pattern
  - `ai-stat/contents/ui/configGeneral.qml:17-19` — Existing alias pattern
  - `ai-stat/contents/ui/configGeneral.qml:33-55` — Existing checkbox pattern

  **Acceptance Criteria**:

  **QA Scenarios:**
  ```
  Scenario: Valid XML after edit
    Tool: Bash
    Steps:
      1. Run: xmllint --noout ai-stat/contents/config/main.xml
      2. Assert exit code is 0
      3. Grep for "enableOpenCode" in the file
    Expected Result: Valid XML, entry found
    Evidence: .sisyphus/evidence/task-2-xml-valid.txt

  Scenario: Config UI loads
    Tool: Bash
    Steps:
      1. Run: grep -c "enableOpenCodeCheck" ai-stat/contents/ui/configGeneral.qml
      2. Assert count >= 2 (alias + checkbox id)
    Expected Result: Checkbox and alias both present
    Evidence: .sisyphus/evidence/task-2-config-ui.txt
  ```

  **Commit**: YES
  - Message: `feat(opencode): add enableOpenCode config toggle`
  - Files: `ai-stat/contents/config/main.xml`, `ai-stat/contents/ui/configGeneral.qml`

- [x] 3. Wire OpenCode into `main.qml` — state, routing, polling, tab

  **What to do**:
  - Add ~25 OpenCode state properties after Antigravity properties (before `Plasma5Support.DataSource`):
    - `ocLoading`, `ocActiveSessions`, `ocTotalSessions`
    - `ocTokInToday/Week/Month`, `ocTokOutToday/Week/Month` (all `double`)
    - `ocDailyTokens`, `ocFineTokens`, `ocRecentSessions` (all `var: []`)
    - `ocModelsUsed` (var: `({})` — MUST use parentheses)
    - `ocRateOutput5m/30m`, `ocRateAll5m/30m` (all `real`)
    - I/O polling: `_ocPids` (var: []), `_ocPrevRchar` (var: `({})`), `ocInstantRate` (real: 0), `_ocIdleTicks` (int: 0), `_ocActiveSince` (int: 0), `_ocPeakBps` (real: 10000)
    - Computed: `ocInstantAllRate`, `ocInstantOutputRate` (readonly, same pattern as gcli)
    - Config: `enableOpenCode: plasmoid.configuration.enableOpenCode !== false`
  - In `executable.onNewData`: add `opencode_stats` routing BEFORE `antigravity_stats` check:
    ```qml
    if (source.indexOf("opencode_stats") >= 0) {
        if (stdout) { try { updateOpenCode(JSON.parse(stdout)) } catch(e) { console.log("OpenCode parse error:", e) } }
        ocLoading = false
    } else if (source.indexOf("antigravity_stats") >= 0) {
    ```
  - In `refreshAll()`: add after `enableAntigravity` block:
    ```qml
    if (enableOpenCode) {
        ocLoading = true
        var ocScript = Qt.resolvedUrl("../code/opencode_stats.py").toString().replace("file://", "")
        executable.connectSource("python3 " + ocScript)
    }
    ```
  - Add `updateOpenCode(o)` function after `updateAntigravity()`: parse JSON, set all `oc*` properties, extract PIDs for I/O polling (same pattern as `updateGeminiCli`)
  - Extend I/O polling:
    - `_hasAnyPids`: add `|| (root.enableOpenCode && root._ocPids.length > 0)`
    - Timer `onTriggered`: `var allPids = root._sessionPids.concat(root._gcliPids).concat(root._ocPids)`
    - `ioSource.onNewData`: add `ocPidSet` lookup, `ocMaxBps`/`ocHasPrev` variables, `isOc` check in loop, `_updateRate` call for OC after loop
  - TabBar: add `QQC2.TabButton` for OpenCode after Antigravity button (icon: `"utilities-terminal"`, set Complementary theme)
  - `_tabMap`: add `if (root.enableOpenCode) m.push("oc")`
  - StackLayout: add Loader for `OpenCodeTab` after AntigravityTab loader

  **Must NOT do**:
  - Do NOT use `int` for token properties — use `double` (overflow at 2.1B)
  - Do NOT use `{}` without parentheses for empty object properties — use `({})`
  - Do NOT refactor existing I/O polling code — only ADD OpenCode PID handling
  - Do NOT change the order of existing tab buttons
  - Do NOT break existing onNewData routing

  **Recommended Agent Profile**:
  - **Category**: `deep`
    - Reason: Complex integration touching multiple sections of a 776-line file. Requires careful placement of code blocks, I/O polling extension, and defensive property binding. Benefits from Opus reasoning.
  - **Skills**: [`kde-plasma-widget-dev`]
    - `kde-plasma-widget-dev`: Critical for DataSource patterns, disconnectSource, Qt.resolvedUrl, empty object gotcha

  **Parallelization**:
  - **Can Run In Parallel**: NO
  - **Parallel Group**: Wave 2 (sequential within wave)
  - **Blocks**: Task 4
  - **Blocked By**: Tasks 1, 2

  **References**:

  **Pattern References**:
  - `ai-stat/contents/ui/main.qml:89-127` — Gemini CLI state properties pattern (copy for `oc` prefix)
  - `ai-stat/contents/ui/main.qml:234-251` — `executable.onNewData` routing (add before antigravity check)
  - `ai-stat/contents/ui/main.qml:380-407` — `refreshAll()` structure (add OpenCode block)
  - `ai-stat/contents/ui/main.qml:483-532` — `updateGeminiCli()` function (copy pattern for `updateOpenCode()`)
  - `ai-stat/contents/ui/main.qml:271-370` — I/O polling `ioSource` + timer (extend for OC PIDs)
  - `ai-stat/contents/ui/main.qml:353` — `_hasAnyPids` computed property (add OC condition)
  - `ai-stat/contents/ui/main.qml:707-773` — TabBar + _tabMap + StackLayout (add OC entries)

  **Acceptance Criteria**:

  **QA Scenarios:**
  ```
  Scenario: Plasmoidviewer loads without errors
    Tool: Bash
    Steps:
      1. Run: timeout 10 plasmoidviewer -a ai-stat 2>&1 | grep -i "error\|opencode" | head -20
      2. Assert no "OpenCode parse error" or QML errors
      3. Verify "OpenCode" tab button exists (grep console for tab creation)
    Expected Result: No errors, OpenCode tab visible
    Evidence: .sisyphus/evidence/task-3-plasmoid-load.txt

  Scenario: Data flows from script to properties
    Tool: Bash
    Steps:
      1. Temporarily add console.log("OC tokens:", JSON.stringify(o.tokens)) in updateOpenCode
      2. Run plasmoidviewer, verify console shows token data
      3. Remove debug log
    Expected Result: Token data appears in console
    Evidence: .sisyphus/evidence/task-3-data-flow.txt

  Scenario: Existing tabs still work
    Tool: Bash
    Steps:
      1. Run plasmoidviewer
      2. Verify Claude tab loads (grep for "Claude parse error" — should be absent)
      3. Verify Gemini CLI tab loads
    Expected Result: No regressions in existing tabs
    Evidence: .sisyphus/evidence/task-3-no-regression.txt
  ```

  **Commit**: YES
  - Message: `feat(opencode): wire state, routing, I/O polling and tab into main.qml`
  - Files: `ai-stat/contents/ui/main.qml`
  - Pre-commit: `timeout 10 plasmoidviewer -a ai-stat 2>&1 | grep -ci error`

- [x] 4. Create `OpenCodeTab.qml` — full tab UI

  **What to do**:
  - Create `ai-stat/contents/ui/tabs/OpenCodeTab.qml`
  - Follow `GeminiCliTab.qml` structure exactly but adapted for OpenCode:
    - Flickable root with `required property var appRoot`
    - ColumnLayout with sections:
  - **Header**: "OpenCode" label + active sessions indicator (green dot + "N active") + BusyIndicator + refresh button
  - **Token Stats**: SectionHeader "Token Stats" + GridLayout with 3 StatCards (Today/Week/Month showing total tokens = input + output)
  - **Dashboard**: Tachometer ONLY (no DualQuotaRing — OpenCode has no quotas). Center the tachometer. Use `ocInstantAllRate`, `ocRateAll30m`, `ocInstantOutputRate`.
  - **12h Chart**: HourlyChart with `rawData: appRoot.ocFineTokens`, `bucketMinutes: 5`
  - **Daily History**: DailyChart with `chartData: appRoot.ocDailyTokens`
  - **Models**: SectionHeader "Models" + Repeater over `Object.keys(appRoot.ocModelsUsed)`. Use `ModelRow` component. Show provider as additional label below model name.
  - **Recent Sessions**: SectionHeader "Recent Sessions" + Repeater. Each session card shows: title, token count, model, provider, duration. Use Rectangle+ColumnLayout pattern from GeminiCliTab.
  - **Footer**: Updated timestamp

  **Must NOT do**:
  - Do NOT use DualQuotaRing (no quotas exist for OpenCode)
  - Do NOT show cost information
  - Do NOT add emoji
  - Do NOT add new imports beyond what GeminiCliTab uses

  **Recommended Agent Profile**:
  - **Category**: `deep`
    - Reason: Full tab UI with multiple sections, component reuse, property bindings. Needs careful attention to layout, data binding, and theme integration. Benefits from Opus.
  - **Skills**: [`kde-plasma-widget-dev`]
    - `kde-plasma-widget-dev`: Theme colorSet, Canvas repaint patterns, QML quirks

  **Parallelization**:
  - **Can Run In Parallel**: NO (needs main.qml properties from Task 3)
  - **Parallel Group**: Wave 2 (after Task 3)
  - **Blocks**: F1-F4
  - **Blocked By**: Task 3

  **References**:

  **Pattern References**:
  - `ai-stat/contents/ui/tabs/GeminiCliTab.qml` — PRIMARY pattern: copy this entire structure, adapt property names from `gcli*` to `oc*`, remove quota rings, adapt sessions section
  - `ai-stat/contents/ui/tabs/ClaudeTab.qml:84-171` — Dashboard layout with rings + tachometer (reference for tachometer-only layout)
  - `ai-stat/contents/ui/components/` — Reusable components: StatCard, SectionHeader, ModelRow, Tachometer, HourlyChart, DailyChart

  **API/Type References**:
  - `appRoot.ocTokInToday/Week/Month` — double, input tokens (includes cache)
  - `appRoot.ocTokOutToday/Week/Month` — double, output tokens
  - `appRoot.ocInstantAllRate` — real, I/O-derived throughput for tachometer `value`
  - `appRoot.ocRateAll30m` — real, 30-min average for tachometer `avgValue`
  - `appRoot.ocInstantOutputRate` — real, output-specific rate for tachometer `innerValue`
  - `appRoot.ocFineTokens` — array of {t, input, output}
  - `appRoot.ocDailyTokens` — array of {day, input, output}
  - `appRoot.ocModelsUsed` — object: {modelName: {input, output, provider}}
  - `appRoot.ocRecentSessions` — array of {id, title, tokens, input, output, model, provider, duration_min}
  - `appRoot.ocActiveSessions` — int
  - `appRoot.ocLoading` — bool

  **Acceptance Criteria**:

  **QA Scenarios:**
  ```
  Scenario: Tab renders with all sections
    Tool: Bash
    Steps:
      1. Run: timeout 15 plasmoidviewer -a ai-stat 2>&1 | head -50
      2. Verify no QML errors related to OpenCodeTab
      3. Check file exists: ls ai-stat/contents/ui/tabs/OpenCodeTab.qml
    Expected Result: Tab loads without errors, file exists
    Evidence: .sisyphus/evidence/task-4-tab-renders.txt

  Scenario: Tab scrolls and shows data
    Tool: Bash
    Steps:
      1. Grep OpenCodeTab.qml for key components: Tachometer, HourlyChart, DailyChart, ModelRow, SectionHeader
      2. Assert all 5 components are present
      3. Verify Flickable is root element
    Expected Result: All required components present
    Evidence: .sisyphus/evidence/task-4-components.txt

  Scenario: No DualQuotaRing used (guardrail check)
    Tool: Bash
    Steps:
      1. Run: grep -c "DualQuotaRing\|QuotaRing" ai-stat/contents/ui/tabs/OpenCodeTab.qml
      2. Assert count is 0
    Expected Result: No quota rings in OpenCode tab
    Evidence: .sisyphus/evidence/task-4-no-rings.txt
  ```

  **Commit**: YES
  - Message: `feat(opencode): add OpenCodeTab with tachometer, charts, models, sessions`
  - Files: `ai-stat/contents/ui/tabs/OpenCodeTab.qml`

---

## Final Verification Wave (MANDATORY — after ALL implementation tasks)

> 4 review agents run in PARALLEL. ALL must APPROVE. Present consolidated results to user and get explicit "okay" before completing.

- [ ] F1. **Plan Compliance Audit** — `oracle`
  Read the plan end-to-end. For each "Must Have": verify implementation exists (read file, grep for component). For each "Must NOT Have": search codebase for forbidden patterns (DualQuotaRing in OpenCodeTab, cost UI, emoji). Check evidence files exist in .sisyphus/evidence/. Compare deliverables against plan.
  Output: `Must Have [N/N] | Must NOT Have [N/N] | Tasks [N/N] | VERDICT: APPROVE/REJECT`

- [ ] F2. **Code Quality Review** — `unspecified-high`
  Review all changed/new files for: QML errors via plasmoidviewer, Python syntax via `python3 -c "import py_compile; py_compile.compile('opencode_stats.py')"`, unused imports, console.log left in production code, missing disconnectSource calls, `int` used instead of `double` for token properties, `{}` without parentheses for empty objects.
  Output: `Python [PASS/FAIL] | QML [PASS/FAIL] | Files [N clean/N issues] | VERDICT`

- [ ] F3. **Real Manual QA** — `unspecified-high`
  Start from clean state. Run `python3 opencode_stats.py | python3 -m json.tool`. Test missing DB scenario. Launch `plasmoidviewer -a ai-stat` and verify all 5 tabs load. Check OpenCode tab shows data. Verify Claude/Gemini CLI tabs still work (no regression). Save to `.sisyphus/evidence/final-qa/`.
  Output: `Scenarios [N/N pass] | Integration [N/N] | Edge Cases [N tested] | VERDICT`

- [ ] F4. **Scope Fidelity Check** — `deep`
  For each task: read "What to do", read actual file. Verify 1:1 — everything in spec was built (no missing), nothing beyond spec was built (no creep). Check "Must NOT do" compliance: no cost UI, no quota rings, no emoji, no session hierarchy, no part table usage. Flag unaccounted changes.
  Output: `Tasks [N/N compliant] | Contamination [CLEAN/N issues] | Unaccounted [CLEAN/N files] | VERDICT`

---

## Commit Strategy

| # | Message | Files | Pre-commit |
|---|---------|-------|------------|
| C1 | `feat(opencode): add backend stats script reading SQLite DB` | `opencode_stats.py` | `python3 opencode_stats.py \| python3 -m json.tool` |
| C2 | `feat(opencode): add enableOpenCode config toggle` | `main.xml`, `configGeneral.qml` | `xmllint --noout main.xml` |
| C3 | `feat(opencode): wire state, routing, I/O polling and tab into main.qml` | `main.qml` | `plasmoidviewer -a ai-stat` loads |
| C4 | `feat(opencode): add OpenCodeTab with tachometer, charts, models, sessions` | `OpenCodeTab.qml` | `plasmoidviewer -a ai-stat` shows tab |

---

## Success Criteria

### Verification Commands
```bash
python3 ai-stat/contents/code/opencode_stats.py | python3 -m json.tool  # Expected: valid JSON, exit 0
xmllint --noout ai-stat/contents/config/main.xml  # Expected: no errors
grep -c "enableOpenCode" ai-stat/contents/config/main.xml  # Expected: 1
grep -c "opencode_stats" ai-stat/contents/ui/main.qml  # Expected: >= 2
ls ai-stat/contents/ui/tabs/OpenCodeTab.qml  # Expected: file exists
timeout 10 plasmoidviewer -a ai-stat 2>&1 | grep -ci "error"  # Expected: 0
```

### Final Checklist
- [ ] All "Must Have" present (token aggregation, charts, models, sessions, tachometer, config)
- [ ] All "Must NOT Have" absent (no cost UI, no quota rings, no emoji, no session hierarchy)
- [ ] Python script produces valid JSON
- [ ] All 5 tabs work in plasmoidviewer
- [ ] Config toggle shows/hides OpenCode tab
