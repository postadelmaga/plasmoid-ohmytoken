import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

import "../code/formatters.js" as Api
import "tabs"
import "charts"
import "components"

PlasmoidItem {
    id: root

    // ── Configuration ──
    property int refreshInterval: plasmoid.configuration.refreshInterval || 300
    property double monthlyBudget: plasmoid.configuration.monthlyBudget || 100
    property bool showCosts: plasmoid.configuration.showCosts !== false
    property int dailyInputLimitM: plasmoid.configuration.dailyInputLimitM || 0
    property int dailyOutputLimitM: plasmoid.configuration.dailyOutputLimitM || 0
    property string geminiApiKey: plasmoid.configuration.geminiApiKey || ""
    property string compactStyle: plasmoid.configuration.compactStyle || "ring"
    property bool enableClaude: plasmoid.configuration.enableClaude !== false
    property bool enableAntigravity: plasmoid.configuration.enableAntigravity !== false
    property bool enableGeminiApi: plasmoid.configuration.enableGeminiApi === true
    property string chartWindows: plasmoid.configuration.chartWindows || "12h"
    property string chartLayout: plasmoid.configuration.chartLayout || "stacked"
    property string sectionLayout: plasmoid.configuration.sectionLayout || ""
    readonly property var chartWindowList: Api.parseChartWindows(chartWindows)
    // Backend lookback = longest configured chart window
    readonly property int fineHours: Api.maxChartHours(chartWindowList)
    onFineHoursChanged: refreshAll()

    property bool onDesktop: Plasmoid.formFactor === 0
    preferredRepresentation: onDesktop ? fullRepresentation : compactRepresentation

    Plasmoid.backgroundHints: PlasmaCore.Types.StandardBackground | PlasmaCore.Types.ShadowBackground

    // ── Claude state ──
    property bool loading: false
    property string subType: ""
    property string tierName: ""
    property int activeSessions: 0
    property int promptsToday: 0
    property int promptsWeek: 0
    property int promptsMonth: 0
    property bool hasLimits: false
    property double limInTokPerDay: 0
    property double limOutTokPerDay: 0
    property double tokInToday: 0
    property double tokOutToday: 0
    property double tokCacheReadToday: 0
    property double tokCacheCreateToday: 0
    property double tokInWeek: 0
    property double tokOutWeek: 0
    property double tokInMonth: 0
    property double tokOutMonth: 0
    property double estCostWeek: 0
    property double estCostTotal: 0
    property var dailyTokens: []
    property var finePoints: []
    // Throughput rates (tok/h, from local_stats.py)
    property real rateOutput5m: 0     // output only (Claude's generated text)
    property real rateOutput30m: 0
    property real rateAll5m: 0        // everything incl. cache_read (quota impact)
    property real rateAll30m: 0
    property var recentSessions: []
    property var activeSessionsList: []
    property var modelsUsed: ({})

    // ── Session window ──
    property int sessionNumber: 0
    property int sessionTotal: 5
    property double sessionEndTs: 0
    property double sessionInputLimit: 0
    property double sessionOutputLimit: 0
    property double sessionInputUsed: 0
    property double sessionOutputUsed: 0

    // ── Real Anthropic usage limits (downloaded from api.anthropic.com) ──
    property bool claudeUsageOk: false
    property string claudeUsageError: ""
    property int claudeSessionPct: 0          // 5-hour window utilization %
    property double claudeSessionResetMs: 0
    property string claudeSessionSeverity: "normal"
    property int claudeWeekPct: 0             // 7-day utilization %
    property double claudeWeekResetMs: 0
    property string claudeWeekSeverity: "normal"
    property int claudeWeekOpusPct: -1        // -1 = not present on plan
    property double claudeWeekOpusResetMs: 0
    property int claudeWeekSonnetPct: -1
    property double claudeWeekSonnetResetMs: 0

    // ── Gemini API state ──
    property bool geminiLoading: false
    property bool geminiOk: false
    property string geminiPlan: ""
    property string geminiError: ""
    property double geminiReqLimit: 0
    property double geminiReqRemaining: 0
    property double geminiTokLimit: 0
    property double geminiTokRemaining: 0
    property var geminiModels: []
    property bool geminiRateLimited: false

    // ── Antigravity state ──
    property bool agLoading: false
    property bool agOk: false
    property string agPlan: ""
    property string agEmail: ""
    property double agPromptCredits: 0
    property double agPromptCreditsMax: 0
    property double agFlowCredits: 0
    property double agFlowCreditsMax: 0
    property double agTokInToday: 0
    property double agTokOutToday: 0
    property double agTokInWeek: 0
    property double agTokOutWeek: 0
    property double agTokInMonth: 0
    property double agTokOutMonth: 0
    property var agDailyTokens: []
    property var agFinePoints: []
    property var agRecentSessions: []
    property var agModelsUsed: ({})
    property var agModels: []
    property int agPid: 0

    // ── Antigravity throughput & realtime ──
    property real agRateAll5m: 0
    property real agRateAll30m: 0
    property real agRateOutput5m: 0
    property real agRateOutput30m: 0
    property real agInstantRate: 0
    readonly property real agInstantAllRate: agInstantRate * (agRateAll5m > 0 ? agRateAll5m : agRateAll30m)
    readonly property real agInstantOutputRate: agInstantRate * (agRateOutput5m > 0 ? agRateOutput5m : agRateOutput30m)
    property bool _agPollPending: false
    property string _agPort: ""
    property string _agCsrf: ""
    property int _agPrevSteps: 0

    // ── OpenCode state ──
    property bool ocLoading: false
    property int ocActiveSessions: 0
    property int ocTotalSessions: 0
    property double ocTokInToday: 0
    property double ocTokOutToday: 0
    property double ocTokInWeek: 0
    property double ocTokOutWeek: 0
    property double ocTokInMonth: 0
    property double ocTokOutMonth: 0
    property var ocDailyTokens: []
    property var ocFinePoints: []
    property var ocRecentSessions: []
    property var ocModelsUsed: ({})
    property real ocRateOutput5m: 0
    property real ocRateOutput30m: 0
    property real ocRateAll5m: 0
    property real ocRateAll30m: 0
    property var _ocPids: []
    property var _ocPrevRchar: ({})
    property real ocInstantRate: 0
    property int _ocIdleTicks: 0
    property int _ocActiveSince: 0
    property real _ocPeakBps: 10000
    readonly property real ocInstantAllRate: ocInstantRate * (ocRateAll5m > 0 ? ocRateAll5m : ocRateAll30m)
    readonly property real ocInstantOutputRate: ocInstantRate * (ocRateOutput5m > 0 ? ocRateOutput5m : ocRateOutput30m)
    property bool enableOpenCode: plasmoid.configuration.enableOpenCode !== false
    property bool enablePi: plasmoid.configuration.enablePi !== false

    // ── Pi state ──
    property bool piLoading: false
    property string piProvider: ""
    property string piModel: ""
    property string piThinkingLevel: ""
    property int piActiveSessions: 0
    property int piTotalSessions: 0
    property int piPromptsToday: 0
    property int piPromptsWeek: 0
    property int piPromptsMonth: 0
    property double piTokInToday: 0
    property double piTokOutToday: 0
    property double piTokInWeek: 0
    property double piTokOutWeek: 0
    property double piTokInMonth: 0
    property double piTokOutMonth: 0
    property double piCostToday: 0
    property double piCostWeek: 0
    property double piCostMonth: 0
    property var piDailyTokens: []
    property var piFinePoints: []
    property var piRecentSessions: []
    property var piModelsUsed: ({})
    property real piRateOutput5m: 0
    property real piRateOutput30m: 0
    property real piRateAll5m: 0
    property real piRateAll30m: 0
    property var _piPids: []
    property var _piPrevRchar: ({})
    property real piInstantRate: 0
    property int _piIdleTicks: 0
    property int _piActiveSince: 0
    property real _piPeakBps: 10000
    readonly property real piInstantAllRate: piInstantRate * (piRateAll5m > 0 ? piRateAll5m : piRateAll30m)
    readonly property real piInstantOutputRate: piInstantRate * (piRateOutput5m > 0 ? piRateOutput5m : piRateOutput30m)

    Plasma5Support.DataSource {
        id: agPollSource
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            root._agPollPending = false
            var stdout = data.stdout.trim()
            if (!stdout || stdout.charAt(0) !== '{') { disconnectSource(source); return }
            try {
                var resp = JSON.parse(stdout)
                var trajs = resp.trajectorySummaries || {}
                var isRunning = false
                var totalSteps = 0
                for (var cid in trajs) {
                    var t = trajs[cid]
                    totalSteps += (t.stepCount || 0)
                    if (t.status && t.status.indexOf("RUNNING") >= 0) isRunning = true
                }
                var stepDelta = Math.max(0, totalSteps - root._agPrevSteps)
                root._agPrevSteps = totalSteps

                var target = 0
                if (isRunning) target = Math.min(1.0, stepDelta / 5.0)
                else if (stepDelta > 0) target = 0.3

                if (target > 0) {
                    if (root.agInstantRate < 0.1) root.agInstantRate = target * 0.7
                    else root.agInstantRate += (target - root.agInstantRate) * 0.5
                } else {
                    root.agInstantRate *= 0.4
                    if (root.agInstantRate < 0.01) root.agInstantRate = 0
                }
            } catch(e) {}
            disconnectSource(source)
        }
    }
    property int _agPollSeq: 0
    Timer {
        interval: 2000
        running: root.enableAntigravity && root.agOk && root._agPort !== "" && (root.expanded || root.onDesktop)
        repeat: true
        onTriggered: {
            if (root._agPollPending || !root._agPort || !root._agCsrf) return
            root._agPollPending = true
            root._agPollSeq = 1 - root._agPollSeq
            var cmd = "curl -s -m 2 -X POST http://127.0.0.1:" + root._agPort
                + "/exa.language_server_pb.LanguageServerService/GetAllCascadeTrajectories"
                + " -H 'X-Codeium-Csrf-Token: " + root._agCsrf + "'"
                + " -H 'Content-Type: application/json' -d '{}'"
                + " #" + root._agPollSeq
            agPollSource.connectSource(cmd)
        }
    }

    // Tick counter for session countdown (only when popup open)
    property int tick: 0
    Timer {
        interval: 30000
        running: root.expanded || root.onDesktop
        repeat: true
        triggeredOnStart: true
        onTriggered: root.tick++
    }

    switchWidth: onDesktop ? 0 : Kirigami.Units.gridUnit * 30
    switchHeight: onDesktop ? 0 : Kirigami.Units.gridUnit * 36

    // ── Data sources ──
    Plasma5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            var stdout = data.stdout.trim()
            if (source.indexOf("pi_stats") >= 0) {
                if (stdout) { try { updatePi(JSON.parse(stdout)) } catch(e) { console.log("Pi parse error:", e) } }
                piLoading = false
            } else if (source.indexOf("opencode_stats") >= 0) {
                if (stdout) { try { updateOpenCode(JSON.parse(stdout)) } catch(e) { console.log("OpenCode parse error:", e) } }
                ocLoading = false
            } else if (source.indexOf("antigravity_stats") >= 0) {
                if (stdout) { try { updateAntigravity(JSON.parse(stdout)) } catch(e) { console.log("Antigravity parse error:", e) } }
                agLoading = false
            } else if (source.indexOf("gemini") >= 0) {
                if (stdout) { try { updateGemini(JSON.parse(stdout)) } catch(e) { console.log("Gemini parse error:", e) } }
                geminiLoading = false
            } else if (source.indexOf("anthropic_usage") >= 0) {
                if (stdout) { try { updateClaudeUsage(JSON.parse(stdout)) } catch(e) { console.log("Claude usage parse error:", e) } }
            } else {
                if (stdout) { try { updateClaude(JSON.parse(stdout)) } catch(e) { console.log("Claude parse error:", e) } }
                loading = false
            }
            disconnectSource(source)
        }
    }

    // ── Realtime tachometer via /proc/pid/io ──
    //
    // Reads rchar (total bytes read, incl. network) from each session process.
    // Sum of all sessions' I/O vs baseline (heartbeat ~250 bps/session) detects streaming.
    // Smoothing: holds "active" for 3s after last detection to cover gaps.
    //
    property var _sessionPids: []       // PIDs of active sessions
    property var _prevRchar: ({})       // pid -> previous rchar value
    property var _pidHold: ({})         // pid -> hold counter for per-pid activity
    property var pidActivity: ({})      // pid -> bool, exposed to cards
    property real instantRate: 0        // activity factor 0-1 (0=idle, 1=streaming)
    property int _idleTicks: 0
    property int _activeSince: 0        // hold counter after last activity detection
    property real _lastMaxBps: 0        // raw I/O intensity for proportional needle
    property real _peakBps: 10000       // adaptive ceiling — starts at 10K, grows with observed peaks, decays slowly

    // Realtime rates: instantRate (0-1) * known rate from Python
    readonly property real instantOutputRate: instantRate * (rateOutput5m > 0 ? rateOutput5m : rateOutput30m)
    readonly property real instantAllRate: instantRate * (rateAll5m > 0 ? rateAll5m : rateAll30m)

    Plasma5Support.DataSource {
        id: ioSource
        engine: "executable"
        connectedSources: []
        onNewData: (source, data) => {
            var stdout = data.stdout.trim()
            root._pollPending = false
            if (!stdout) { disconnectSource(source); return }

            // Parse grep output: "/proc/PID/io:rchar: VALUE"
            // Split by Claude vs Gemini PIDs
            var lines = stdout.split("\n")
            var claudeMaxBps = 0, ocMaxBps = 0
            var claudeHasPrev = false, ocHasPrev = false
            var pidBps = {}  // per-pid bps for activity tracking

            // Build PID lookup sets
            var claudePidSet = {}
            for (var ci = 0; ci < root._sessionPids.length; ci++) claudePidSet[root._sessionPids[ci]] = true
            var ocPidSet = {}
            for (var oi = 0; oi < root._ocPids.length; oi++) ocPidSet[root._ocPids[oi]] = true

            for (var i = 0; i < lines.length; i++) {
                var line = lines[i]
                var pidStart = line.indexOf("/proc/") + 6
                var pidEnd = line.indexOf("/io:")
                if (pidStart < 6 || pidEnd < 0) continue
                var pid = line.substring(pidStart, pidEnd)
                var rchar = parseInt(line.substring(line.lastIndexOf(" ") + 1))
                if (isNaN(rchar)) continue

                var isClaude = claudePidSet[pid] || false
                var isOc = ocPidSet[pid] || false
                var prevMap = isClaude ? root._prevRchar : root._ocPrevRchar
                var prev = prevMap[pid] || 0

                if (prev > 0) {
                    var bps = (rchar - prev)
                    pidBps[pid] = bps
                    if (isClaude) { if (bps > claudeMaxBps) claudeMaxBps = bps; claudeHasPrev = true }
                    if (isOc) { if (bps > ocMaxBps) ocMaxBps = bps; ocHasPrev = true }
                }
                prevMap[pid] = rchar
            }

            // Update per-PID activity map (with 3-tick hold)
            var hold = root._pidHold
            var act = {}
            for (var p in pidBps) {
                if (pidBps[p] > 1000) hold[p] = 3
                else if ((hold[p] || 0) > 0) hold[p]--
                act[p] = (hold[p] || 0) > 0
            }
            // Decay PIDs not seen this tick
            for (var hp in hold) {
                if (!(hp in pidBps)) {
                    hold[hp]--
                    if (hold[hp] > 0) act[hp] = true
                    else delete hold[hp]
                }
            }
            root._pidHold = hold
            root.pidActivity = act

            // Update Claude rate
            if (claudeHasPrev) _updateRate(claudeMaxBps, "_activeSince", "_idleTicks", "_peakBps", "instantRate")
            else if (root._sessionPids.length === 0) { root.instantRate = 0 }

            // Update OpenCode rate
            if (ocHasPrev) _updateRate(ocMaxBps, "_ocActiveSince", "_ocIdleTicks", "_ocPeakBps", "ocInstantRate")
            else if (root._ocPids.length === 0) { root.ocInstantRate = 0 }

            // Update Pi rate
            var piPidSet = {}
            for (var pi2 = 0; pi2 < root._piPids.length; pi2++) piPidSet[root._piPids[pi2]] = true
            var piMaxBps = 0, piHasPrev = false
            for (var pi3 = 0; pi3 < lines.length; pi3++) {
                var pline = lines[pi3]
                var pPidStart = pline.indexOf("/proc/") + 6
                var pPidEnd = pline.indexOf("/io:")
                if (pPidStart < 6 || pPidEnd < 0) continue
                var pPid = pline.substring(pPidStart, pPidEnd)
                if (!piPidSet[pPid]) continue
                var pRchar = parseInt(pline.substring(pline.lastIndexOf(" ") + 1))
                if (isNaN(pRchar)) continue
                var pPrev = root._piPrevRchar[pPid] || 0
                if (pPrev > 0) { var pBps = pRchar - pPrev; if (pBps > piMaxBps) piMaxBps = pBps; piHasPrev = true }
                root._piPrevRchar[pPid] = pRchar
            }
            if (piHasPrev) _updateRate(piMaxBps, "_piActiveSince", "_piIdleTicks", "_piPeakBps", "piInstantRate")
            else if (root._piPids.length === 0) { root.piInstantRate = 0 }

            disconnectSource(source)
        }
    }

    function _updateRate(maxBps, activeSinceProp, idleTicksProp, peakBpsProp, rateProp) {
        var isActive = (maxBps > 1000)

        if (isActive) root[activeSinceProp] = 3
        else if (root[activeSinceProp] > 0) root[activeSinceProp]--
        var smoothedActive = root[activeSinceProp] > 0

        if (smoothedActive) {
            root[idleTicksProp] = 0
            if (maxBps > root[peakBpsProp]) root[peakBpsProp] = maxBps
            else root[peakBpsProp] = Math.max(10000, root[peakBpsProp] * 0.995)
            var intensity = Math.min(1.0, Math.max(0.05, (maxBps - 1000) / (root[peakBpsProp] - 100)))
            var target = 0.15 + intensity * 0.85
            if (root[rateProp] < 0.2) root[rateProp] = target * 0.8
            else root[rateProp] += (target - root[rateProp]) * 0.6
        } else {
            root[idleTicksProp]++
            if (root[idleTicksProp] > 1) {
                root[rateProp] *= 0.45
                if (root[rateProp] < 0.01) root[rateProp] = 0
            }
        }
    }

    property int _pollSeq: 0
    property bool _pollPending: false
    property bool _hasAnyPids: (root.enableClaude && root._sessionPids.length > 0) || (root.enableOpenCode && root._ocPids.length > 0) || (root.enablePi && root._piPids.length > 0)
    Timer {
        interval: 1000
        running: root._hasAnyPids && (root.expanded || root.onDesktop || root.compactStyle === "tacho")
        repeat: true
        onTriggered: {
            if (root._pollPending) return
            var allPids = root._sessionPids.concat(root._ocPids).concat(root._piPids)
            if (allPids.length === 0) return
            root._pollPending = true
            root._pollSeq = 1 - root._pollSeq
            var cmd = "grep -H ^rchar:"
            for (var i = 0; i < allPids.length; i++)
                cmd += " /proc/" + allPids[i] + "/io"
            cmd += " 2>/dev/null #" + root._pollSeq
            ioSource.connectSource(cmd)
        }
    }

    // ── Timers ──
    Timer {
        interval: (root.activeSessions > 0 || root.piActiveSessions > 0) ? 30000 : root.refreshInterval * 1000
        running: true; repeat: true; triggeredOnStart: true
        onTriggered: refreshAll()
    }

    // ── Data functions ──
    function refreshAll() {
        if (enableClaude) {
            loading = true
            var claudeScript = Qt.resolvedUrl("../code/local_stats.py").toString().replace("file://", "")
            var limitArgs = ""
            if (dailyInputLimitM > 0) limitArgs += " --input-limit " + dailyInputLimitM
            if (dailyOutputLimitM > 0) limitArgs += " --output-limit " + dailyOutputLimitM
            executable.connectSource("python3 " + claudeScript + limitArgs + " --fine-hours " + fineHours)

            // Real session/weekly limits from Anthropic's usage endpoint
            var usageScript = Qt.resolvedUrl("../code/anthropic_usage.py").toString().replace("file://", "")
            executable.connectSource("python3 " + usageScript)
        }

        if (enableGeminiApi && geminiApiKey) {
            geminiLoading = true
            var geminiScript = Qt.resolvedUrl("../code/gemini_stats.py").toString().replace("file://", "")
            executable.connectSource("python3 " + geminiScript + " " + geminiApiKey)
        }

        if (enableAntigravity) {
            agLoading = true
            var agScript = Qt.resolvedUrl("../code/antigravity_stats.py").toString().replace("file://", "")
            executable.connectSource("python3 " + agScript + " --fine-hours " + fineHours)
        }

        if (enableOpenCode) {
            ocLoading = true
            var ocScript = Qt.resolvedUrl("../code/opencode_stats.py").toString().replace("file://", "")
            executable.connectSource("python3 " + ocScript + " --fine-hours " + fineHours)
        }

        if (enablePi) {
            piLoading = true
            var piScript = Qt.resolvedUrl("../code/pi_stats.py").toString().replace("file://", "")
            executable.connectSource("python3 " + piScript + " --fine-hours " + fineHours)
        }
    }

    function updateClaude(s) {
        subType = s.subscription.type || "unknown"
        tierName = Api.tierLabel(s.subscription.tier)
        activeSessions = s.sessions.active || 0
        promptsToday = s.prompts.today || 0
        promptsWeek = s.prompts.week || 0
        promptsMonth = s.prompts.month || 0
        if (s.limits) {
            hasLimits = true
            limInTokPerDay = s.limits.input_tokens_per_day || 0
            limOutTokPerDay = s.limits.output_tokens_per_day || 0
        }
        tokInToday = (s.tokens.today.input || 0) + (s.tokens.today.cache_read || 0) + (s.tokens.today.cache_create || 0)
        tokOutToday = s.tokens.today.output || 0
        tokCacheReadToday = s.tokens.today.cache_read || 0
        tokCacheCreateToday = s.tokens.today.cache_create || 0
        tokInWeek = (s.tokens.week.input || 0) + (s.tokens.week.cache_read || 0) + (s.tokens.week.cache_create || 0)
        tokOutWeek = s.tokens.week.output || 0
        tokInMonth = (s.tokens.month.input || 0) + (s.tokens.month.cache_read || 0) + (s.tokens.month.cache_create || 0)
        tokOutMonth = s.tokens.month.output || 0
        estCostWeek = s.est_cost.week || 0
        estCostTotal = s.est_cost.total || 0
        dailyTokens = s.daily_tokens || []
        finePoints = s.fine_points || []
        if (s.throughput) {
            rateOutput5m = s.throughput.rate_output_5m || 0
            rateOutput30m = s.throughput.rate_output_30m || 0
            rateAll5m = s.throughput.rate_all_5m || 0
            rateAll30m = s.throughput.rate_all_30m || 0
        }
        recentSessions = s.recent_sessions || []
        activeSessionsList = s.active_sessions || []
        modelsUsed = s.models_used || {}

        // Extract PIDs for realtime /proc/pid/io monitoring
        var pids = []
        var sessions = s.active_sessions || []
        for (var i = 0; i < sessions.length; i++) {
            if (sessions[i].pid) pids.push(String(sessions[i].pid))
        }
        // Only reset rchar baseline when PIDs actually change
        var pidsChanged = pids.length !== _sessionPids.length
        if (!pidsChanged) {
            for (var j = 0; j < pids.length; j++) {
                if (pids[j] !== _sessionPids[j]) { pidsChanged = true; break }
            }
        }
        _sessionPids = pids
        if (pidsChanged) _prevRchar = {}

        if (s.session_window) {
            sessionNumber = s.session_window.number || 0
            sessionTotal = s.session_window.total || 5
            sessionEndTs = s.session_window.end_ts || 0
            sessionInputLimit = s.session_window.input_limit || 0
            sessionOutputLimit = s.session_window.output_limit || 0
            sessionInputUsed = s.session_window.input_used || 0
            sessionOutputUsed = s.session_window.output_used || 0
        }
    }

    function updateClaudeUsage(u) {
        claudeUsageOk = u.ok || false
        claudeUsageError = u.error || ""
        if (!claudeUsageOk) return
        var sev = u.severity || {}
        var s = u.session || {}
        claudeSessionPct = s.percent || 0
        claudeSessionResetMs = s.resets_at_ms || 0
        claudeSessionSeverity = sev.session || "normal"
        var w = u.weekly || {}
        claudeWeekPct = w.percent || 0
        claudeWeekResetMs = w.resets_at_ms || 0
        claudeWeekSeverity = sev.weekly || "normal"
        var wo = u.weekly_opus
        claudeWeekOpusPct = wo ? (wo.percent || 0) : -1
        claudeWeekOpusResetMs = wo ? (wo.resets_at_ms || 0) : 0
        var ws = u.weekly_sonnet
        claudeWeekSonnetPct = ws ? (ws.percent || 0) : -1
        claudeWeekSonnetResetMs = ws ? (ws.resets_at_ms || 0) : 0
    }

    function updateGemini(g) {
        geminiOk = g.ok || false
        geminiPlan = g.plan || "unknown"
        geminiError = g.error || ""
        geminiRateLimited = g.rate_limited || false
        var rl = g.rate_limits || {}
        geminiReqLimit = rl["x-ratelimit-limit-requests"] || 0
        geminiReqRemaining = rl["x-ratelimit-remaining-requests"] || 0
        geminiTokLimit = rl["x-ratelimit-limit-tokens"] || 0
        geminiTokRemaining = rl["x-ratelimit-remaining-tokens"] || 0
        geminiModels = g.models || []
    }

    function updateAntigravity(a) {
        agOk = a.ok || false
        agPlan = a.plan || ""
        agEmail = a.email || ""
        var cr = a.credits || {}
        agPromptCredits = cr.prompt || 0
        agPromptCreditsMax = cr.prompt_max || 0
        agFlowCredits = cr.flow || 0
        agFlowCreditsMax = cr.flow_max || 0
        var t = a.tokens || {}
        var td = t.today || {}; var tw = t.week || {}; var tm = t.month || {}
        agTokInToday = td.input || 0
        agTokOutToday = td.output || 0
        agTokInWeek = tw.input || 0
        agTokOutWeek = tw.output || 0
        agTokInMonth = tm.input || 0
        agTokOutMonth = tm.output || 0
        if (a.throughput) {
            agRateOutput5m = a.throughput.rate_output_5m || 0
            agRateOutput30m = a.throughput.rate_output_30m || 0
            agRateAll5m = a.throughput.rate_all_5m || 0
            agRateAll30m = a.throughput.rate_all_30m || 0
        }
        agDailyTokens = a.daily_tokens || []
        agFinePoints = a.fine_points || []
        agRecentSessions = a.recent_sessions || []
        agModelsUsed = a.models_used || {}
        agModels = a.models || []
        agPid = a.pid || 0
        // Save connection info for lightweight curl polling
        if (a.port) _agPort = String(a.port)
        if (a.csrf) _agCsrf = a.csrf
    }

    function updateOpenCode(o) {
        ocActiveSessions = (o.sessions || {}).active || 0
        ocTotalSessions = (o.sessions || {}).total || 0
        var t = o.tokens || {}
        var td = t.today || {}; var tw = t.week || {}; var tm = t.month || {}
        ocTokInToday = (td.input || 0) + (td.cache_read || 0) + (td.cache_write || 0)
        ocTokOutToday = td.output || 0
        ocTokInWeek = (tw.input || 0) + (tw.cache_read || 0) + (tw.cache_write || 0)
        ocTokOutWeek = tw.output || 0
        ocTokInMonth = (tm.input || 0) + (tm.cache_read || 0) + (tm.cache_write || 0)
        ocTokOutMonth = tm.output || 0
        if (o.throughput) {
            ocRateOutput5m = o.throughput.rate_output_5m || 0
            ocRateOutput30m = o.throughput.rate_output_30m || 0
            ocRateAll5m = o.throughput.rate_all_5m || 0
            ocRateAll30m = o.throughput.rate_all_30m || 0
        }
        ocDailyTokens = o.daily_tokens || []
        ocFinePoints = o.fine_points || []
        ocRecentSessions = o.recent_sessions || []
        ocModelsUsed = o.models_used || {}
        var pids = []
        var sessions = o.active_sessions || []
        for (var i = 0; i < sessions.length; i++) {
            var spids = sessions[i].pids || []
            for (var k = 0; k < spids.length; k++) pids.push(String(spids[k]))
            if (spids.length === 0 && sessions[i].pid) pids.push(String(sessions[i].pid))
        }
        var pidsChanged = pids.length !== _ocPids.length
        if (!pidsChanged) {
            for (var j = 0; j < pids.length; j++) {
                if (pids[j] !== _ocPids[j]) { pidsChanged = true; break }
            }
        }
        _ocPids = pids
        if (pidsChanged) _ocPrevRchar = {}
    }

    function updatePi(p) {
        var s = p.settings || {}
        piProvider = s.provider || ""
        piModel = s.model || ""
        piThinkingLevel = s.thinking_level || ""
        piActiveSessions = (p.sessions || {}).active || 0
        piTotalSessions = (p.sessions || {}).total || 0
        piPromptsToday = (p.prompts || {}).today || 0
        piPromptsWeek = (p.prompts || {}).week || 0
        piPromptsMonth = (p.prompts || {}).month || 0
        var t = p.tokens || {}
        var td = t.today || {}; var tw = t.week || {}; var tm = t.month || {}
        piTokInToday = (td.input || 0) + (td.cache_read || 0) + (td.cache_write || 0)
        piTokOutToday = td.output || 0
        piTokInWeek = (tw.input || 0) + (tw.cache_read || 0) + (tw.cache_write || 0)
        piTokOutWeek = tw.output || 0
        piTokInMonth = (tm.input || 0) + (tm.cache_read || 0) + (tm.cache_write || 0)
        piTokOutMonth = tm.output || 0
        var c = p.cost || {}
        piCostToday = c.today || 0
        piCostWeek = c.week || 0
        piCostMonth = c.month || 0
        if (p.throughput) {
            piRateOutput5m = p.throughput.rate_output_5m || 0
            piRateOutput30m = p.throughput.rate_output_30m || 0
            piRateAll5m = p.throughput.rate_all_5m || 0
            piRateAll30m = p.throughput.rate_all_30m || 0
        }
        piDailyTokens = p.daily_tokens || []
        piFinePoints = p.fine_points || []
        piRecentSessions = p.recent_sessions || []
        piModelsUsed = p.models_used || {}
        // Extract PIDs for I/O polling
        var pids = []
        var sessions = p.active_sessions || []
        for (var i = 0; i < sessions.length; i++) {
            var spids = sessions[i].pids || []
            for (var k = 0; k < spids.length; k++) pids.push(String(spids[k]))
            if (spids.length === 0 && sessions[i].pid) pids.push(String(sessions[i].pid))
        }
        var pidsChanged = pids.length !== _piPids.length
        if (!pidsChanged) {
            for (var j = 0; j < pids.length; j++) {
                if (pids[j] !== _piPids[j]) { pidsChanged = true; break }
            }
        }
        _piPids = pids
        if (pidsChanged) _piPrevRchar = {}
    }

    // ─── Compact Representation ───
    compactRepresentation: Item {
        Layout.minimumWidth: compactRow.implicitWidth + Kirigami.Units.smallSpacing * 2
        Layout.preferredWidth: compactRow.implicitWidth + Kirigami.Units.smallSpacing * 2

        RowLayout {
            id: compactRow
            anchors.centerIn: parent
            spacing: Kirigami.Units.smallSpacing

            // ── Ring mode ──
            Rectangle {
                width: 8; height: 8; radius: 4
                visible: root.compactStyle === "ring"
                color: root.activeSessions > 0 ? Kirigami.Theme.positiveTextColor : Kirigami.Theme.disabledTextColor
                Layout.alignment: Qt.AlignVCenter
            }

            Canvas {
                id: miniRing
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
                visible: root.compactStyle === "ring" && root.sessionInputLimit > 0
                property real pct: root.sessionInputLimit > 0 ? Math.min(1.0, root.sessionInputUsed / root.sessionInputLimit) : 0
                onPctChanged: requestPaint()
                onPaint: {
                    var ctx = getContext("2d"); ctx.reset()
                    var cx = width / 2, cy = height / 2, r = Math.min(cx, cy) - 1
                    ctx.beginPath(); ctx.arc(cx, cy, r, 0, 2 * Math.PI); ctx.lineWidth = 2
                    ctx.strokeStyle = Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.15); ctx.stroke()
                    if (pct > 0) {
                        ctx.beginPath(); ctx.arc(cx, cy, r, -Math.PI/2, -Math.PI/2 + 2*Math.PI*pct); ctx.lineWidth = 2
                        ctx.strokeStyle = pct > 0.9 ? Kirigami.Theme.negativeTextColor : pct > 0.7 ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.positiveTextColor; ctx.stroke()
                    }
                }
            }

            PlasmaComponents.Label {
                visible: root.compactStyle === "ring"
                text: {
                    if (root.sessionInputLimit > 0) return Math.round((root.sessionInputUsed / root.sessionInputLimit) * 100) + "%"
                    if (root.promptsToday > 0) return root.promptsToday + "p"
                    return root.tierName || "AI"
                }
                font.pointSize: Kirigami.Theme.smallFont.pointSize
            }

            // ── Tacho mode: just the gauge ──
            Item {
                id: miniTacho
                Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                visible: root.compactStyle === "tacho"

                property real pct: Math.max(root.instantRate, root.ocInstantRate, root.piInstantRate)
                readonly property real _startRad: 3 * Math.PI / 4
                readonly property real _sweepRad: 3 * Math.PI / 2
                readonly property color _color: pct > 0.8 ? Kirigami.Theme.negativeTextColor
                                              : pct > 0.5 ? Kirigami.Theme.neutralTextColor
                                              : Kirigami.Theme.positiveTextColor

                Canvas {
                    id: miniTachoBg
                    anchors.fill: parent
                    onPaint: {
                        var ctx = getContext("2d"); ctx.reset()
                        var cx = width / 2, cy = height / 2, r = Math.min(cx, cy) - 1
                        var startA = miniTacho._startRad, sweepA = miniTacho._sweepRad
                        var tc = Kirigami.Theme.textColor
                        ctx.beginPath(); ctx.arc(cx, cy, r, startA, startA + sweepA)
                        ctx.lineWidth = 2; ctx.lineCap = "butt"
                        ctx.strokeStyle = Qt.rgba(tc.r, tc.g, tc.b, 0.12); ctx.stroke()
                    }
                    Component.onCompleted: requestPaint()
                }

                Canvas {
                    id: miniTachoArc
                    anchors.fill: parent
                    property real pct: miniTacho.pct
                    onPctChanged: requestPaint()
                    onPaint: {
                        var ctx = getContext("2d"); ctx.reset()
                        if (pct <= 0) return
                        var cx = width / 2, cy = height / 2, r = Math.min(cx, cy) - 1
                        var startA = miniTacho._startRad, sweepA = miniTacho._sweepRad
                        ctx.beginPath(); ctx.arc(cx, cy, r, startA, startA + sweepA * pct)
                        ctx.lineWidth = 2; ctx.lineCap = "round"
                        ctx.strokeStyle = miniTacho._color; ctx.stroke()
                    }
                }

                // Needle
                Item {
                    x: parent.width / 2; y: parent.height / 2
                    rotation: (miniTacho._startRad + miniTacho._sweepRad * miniTacho.pct) * (180 / Math.PI) + 90
                    Behavior on rotation {
                        RotationAnimation {
                            duration: 350; easing.type: Easing.OutBack; easing.overshoot: 1.0
                            direction: RotationAnimation.Shortest
                        }
                    }
                    Rectangle {
                        x: -0.5; y: -(miniTacho.height / 2 - 4)
                        width: 1.5; height: miniTacho.height / 2 - 4
                        radius: 0.75
                        color: miniTacho._color
                    }
                }
                // Hub dot
                Rectangle {
                    x: parent.width / 2 - 1.5; y: parent.height / 2 - 1.5
                    width: 3; height: 3; radius: 1.5
                    color: Kirigami.Theme.textColor; opacity: 0.4
                }
            }
        }

        MouseArea { anchors.fill: parent; onClicked: root.expanded = !root.expanded }
    }

    // ─── Full Representation ───
    fullRepresentation: Item {
        Layout.preferredWidth: root.onDesktop ? -1 : Kirigami.Units.gridUnit * 32
        Layout.preferredHeight: root.onDesktop ? -1 : Kirigami.Units.gridUnit * 38
        Layout.minimumWidth: Kirigami.Units.gridUnit * 20
        Layout.minimumHeight: Kirigami.Units.gridUnit * 14
        Layout.fillWidth: root.onDesktop
        Layout.fillHeight: root.onDesktop

        Kirigami.Theme.colorSet: Kirigami.Theme.Complementary
        Kirigami.Theme.inherit: false


        ColumnLayout {
            id: fullRepCol
            anchors.fill: parent
            spacing: 0

            QQC2.TabBar {
                id: tabBar
                Layout.fillWidth: true
                Kirigami.Theme.colorSet: Kirigami.Theme.Complementary
                Kirigami.Theme.inherit: false

                QQC2.TabButton {
                    icon.source: Qt.resolvedUrl("icons/summary.svg")
                    icon.width: Kirigami.Units.iconSizes.smallMedium
                    icon.height: Kirigami.Units.iconSizes.smallMedium
                    display: QQC2.AbstractButton.IconOnly
                    QQC2.ToolTip.text: i18n("Summary")
                    QQC2.ToolTip.visible: hovered
                    QQC2.ToolTip.delay: 500
                    Kirigami.Theme.colorSet: Kirigami.Theme.Complementary
                    Kirigami.Theme.inherit: false
                }
                QQC2.TabButton {
                    visible: root.enableClaude
                    icon.source: Qt.resolvedUrl("icons/claude.svg")
                    icon.width: Kirigami.Units.iconSizes.smallMedium
                    icon.height: Kirigami.Units.iconSizes.smallMedium
                    display: QQC2.AbstractButton.IconOnly
                    QQC2.ToolTip.text: i18n("Claude")
                    QQC2.ToolTip.visible: hovered
                    QQC2.ToolTip.delay: 500
                    Kirigami.Theme.colorSet: Kirigami.Theme.Complementary
                    Kirigami.Theme.inherit: false
                }
                QQC2.TabButton {
                    visible: root.enableAntigravity
                    icon.source: Qt.resolvedUrl("icons/antigravity.png")
                    icon.width: Kirigami.Units.iconSizes.smallMedium
                    icon.height: Kirigami.Units.iconSizes.smallMedium
                    display: QQC2.AbstractButton.IconOnly
                    QQC2.ToolTip.text: i18n("agy (Google Antigravity)")
                    QQC2.ToolTip.visible: hovered
                    QQC2.ToolTip.delay: 500
                    Kirigami.Theme.colorSet: Kirigami.Theme.Complementary
                    Kirigami.Theme.inherit: false
                }
                QQC2.TabButton {
                    visible: root.enablePi
                    icon.source: Qt.resolvedUrl("icons/pi.svg")
                    icon.width: Kirigami.Units.iconSizes.smallMedium
                    icon.height: Kirigami.Units.iconSizes.smallMedium
                    display: QQC2.AbstractButton.IconOnly
                    QQC2.ToolTip.text: i18n("Pi")
                    QQC2.ToolTip.visible: hovered
                    QQC2.ToolTip.delay: 500
                    Kirigami.Theme.colorSet: Kirigami.Theme.Complementary
                    Kirigami.Theme.inherit: false
                }
                QQC2.TabButton {
                    visible: root.enableOpenCode
                    icon.source: Qt.resolvedUrl("icons/opencode.svg")
                    icon.width: Kirigami.Units.iconSizes.smallMedium
                    icon.height: Kirigami.Units.iconSizes.smallMedium
                    display: QQC2.AbstractButton.IconOnly
                    QQC2.ToolTip.text: i18n("OpenCode")
                    QQC2.ToolTip.visible: hovered
                    QQC2.ToolTip.delay: 500
                    Kirigami.Theme.colorSet: Kirigami.Theme.Complementary
                    Kirigami.Theme.inherit: false
                }
                QQC2.TabButton {
                    visible: root.enableGeminiApi
                    icon.source: Qt.resolvedUrl("icons/gemini.png")
                    icon.width: Kirigami.Units.iconSizes.smallMedium
                    icon.height: Kirigami.Units.iconSizes.smallMedium
                    display: QQC2.AbstractButton.IconOnly
                    QQC2.ToolTip.text: i18n("Gemini API")
                    QQC2.ToolTip.visible: hovered
                    QQC2.ToolTip.delay: 500
                    Kirigami.Theme.colorSet: Kirigami.Theme.Complementary
                    Kirigami.Theme.inherit: false
                }
            }

            // Map visible tab index to service
            property var _tabMap: {
                var m = ["summary"]
                if (root.enableClaude) m.push("claude")
                if (root.enableAntigravity) m.push("ag")
                if (root.enablePi) m.push("pi")
                if (root.enableOpenCode) m.push("oc")
                if (root.enableGeminiApi) m.push("gemini")
                return m
            }
            property string _activeTab: _tabMap[tabBar.currentIndex] || ""

            StackLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                currentIndex: tabBar.currentIndex

                Loader {
                    active: fullRepCol._activeTab === "summary"
                    sourceComponent: Component { SummaryTab { appRoot: root } }
                }
                Loader {
                    visible: root.enableClaude
                    active: fullRepCol._activeTab === "claude"
                    sourceComponent: Component { ClaudeTab { appRoot: root } }
                }
                Loader {
                    visible: root.enableAntigravity
                    active: fullRepCol._activeTab === "ag"
                    sourceComponent: Component { AntigravityTab { appRoot: root } }
                }
                Loader {
                    visible: root.enablePi
                    active: fullRepCol._activeTab === "pi"
                    sourceComponent: Component { PiTab { appRoot: root } }
                }
                Loader {
                    visible: root.enableOpenCode
                    active: fullRepCol._activeTab === "oc"
                    sourceComponent: Component { OpenCodeTab { appRoot: root } }
                }
                Loader {
                    visible: root.enableGeminiApi
                    active: fullRepCol._activeTab === "gemini"
                    sourceComponent: Component { GeminiTab { appRoot: root } }
                }
            }
        }
    }
}
