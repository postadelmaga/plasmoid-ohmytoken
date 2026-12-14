import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami

import "../../code/formatters.js" as Api
import "../../code/layout.js" as Lay
import "../charts"
import "../components"

Flickable {
    id: summaryTab

    required property var appRoot
    // Section order/visibility from the layout editor
    readonly property var _lay: Lay.resolve(appRoot.sectionLayout, "summary")

    contentWidth: width
    contentHeight: summaryCol.implicitHeight + Kirigami.Units.largeSpacing
    clip: true
    flickableDirection: Flickable.VerticalFlick
    QQC2.ScrollBar.vertical: QQC2.ScrollBar { id: scrollBar; policy: QQC2.ScrollBar.AsNeeded }

    // Aggregate helpers
    readonly property double totalTokToday: {
        var t = 0
        if (appRoot.enableClaude) t += appRoot.tokInToday + appRoot.tokOutToday
        if (appRoot.enableAntigravity) t += appRoot.agTokInToday + appRoot.agTokOutToday
        if (appRoot.enableOpenCode) t += appRoot.ocTokInToday + appRoot.ocTokOutToday
        if (appRoot.enablePi) t += appRoot.piTokInToday + appRoot.piTokOutToday
        return t
    }
    readonly property double totalTokWeek: {
        var t = 0
        if (appRoot.enableClaude) t += appRoot.tokInWeek + appRoot.tokOutWeek
        if (appRoot.enableAntigravity) t += appRoot.agTokInWeek + appRoot.agTokOutWeek
        if (appRoot.enableOpenCode) t += appRoot.ocTokInWeek + appRoot.ocTokOutWeek
        if (appRoot.enablePi) t += appRoot.piTokInWeek + appRoot.piTokOutWeek
        return t
    }
    readonly property double totalTokMonth: {
        var t = 0
        if (appRoot.enableClaude) t += appRoot.tokInMonth + appRoot.tokOutMonth
        if (appRoot.enableAntigravity) t += appRoot.agTokInMonth + appRoot.agTokOutMonth
        if (appRoot.enableOpenCode) t += appRoot.ocTokInMonth + appRoot.ocTokOutMonth
        if (appRoot.enablePi) t += appRoot.piTokInMonth + appRoot.piTokOutMonth
        return t
    }
    readonly property int totalActiveSessions: {
        var n = 0
        if (appRoot.enableClaude) n += appRoot.activeSessions
        if (appRoot.enableOpenCode) n += appRoot.ocActiveSessions
        if (appRoot.enablePi) n += appRoot.piActiveSessions
        return n
    }
    readonly property real combinedRate: Math.max(appRoot.instantAllRate, appRoot.ocInstantAllRate, appRoot.agInstantAllRate, appRoot.piInstantAllRate)
    readonly property real combinedOutputRate: Math.max(appRoot.instantOutputRate, appRoot.ocInstantOutputRate, appRoot.agInstantOutputRate, appRoot.piInstantOutputRate)
    readonly property real combinedAvg: Math.max(appRoot.rateAll30m, appRoot.ocRateAll30m, appRoot.agRateAll30m, appRoot.piRateAll30m)

    // Merge multiple [{<keyField>, input, output}, ...] arrays by key, summing input/output.
    // Preserves the temporal order from the longest input source (each provider produces
    // its own already-ordered window — the longest one is the safest canonical sequence,
    // and "HH:MM" lex-sort would break across-midnight 12h windows).
    function mergeByKey(sources, keyField) {
        var canonical = []
        for (var s = 0; s < sources.length; s++) {
            var arr = sources[s] || []
            if (arr.length > canonical.length) canonical = arr
        }
        if (canonical.length === 0) return []

        var out = new Array(canonical.length)
        var idx = {}
        for (var i = 0; i < canonical.length; i++) {
            var k = canonical[i][keyField]
            var row = { input: 0, output: 0 }
            row[keyField] = k
            out[i] = row
            idx[k] = i
        }
        for (var s2 = 0; s2 < sources.length; s2++) {
            var arr2 = sources[s2] || []
            for (var j = 0; j < arr2.length; j++) {
                var r = arr2[j]
                if (!r) continue
                var pos = idx[r[keyField]]
                if (pos === undefined) continue  // key not in canonical window — drop
                out[pos].input += (r.input || 0)
                out[pos].output += (r.output || 0)
            }
        }
        return out
    }

    GridLayout {
        id: summaryCol
        width: parent.width - Kirigami.Units.smallSpacing - (scrollBar.visible ? scrollBar.width : 0)
        columns: 1
        columnSpacing: 0
        rowSpacing: Kirigami.Units.mediumSpacing

        // Header
        RowLayout {
            Layout.row: Lay.row(_lay, "header", 0)
            visible: Lay.shown(_lay, "header")
            Layout.fillWidth: true
            Layout.margins: Kirigami.Units.smallSpacing

            PlasmaComponents.Label {
                text: i18n("All Providers")
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                opacity: 0.5
                Layout.fillWidth: true
            }
            Item { Layout.fillWidth: true }

            RowLayout {
                visible: summaryTab.totalActiveSessions > 0
                spacing: Kirigami.Units.smallSpacing / 2
                Rectangle { width: 7; height: 7; radius: 3.5; color: Kirigami.Theme.positiveTextColor }
                PlasmaComponents.Label {
                    text: summaryTab.totalActiveSessions + " active"
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    color: Kirigami.Theme.positiveTextColor; opacity: 0.7
                }
            }

            QQC2.ToolButton { icon.name: "view-refresh"; onClicked: appRoot.refreshAll() }
        }

        // Claude session/weekly limits (real, from Anthropic — visible regardless of provider)
        ColumnLayout {
            Layout.row: Lay.row(_lay, "limits", 0)
            visible: Lay.shown(_lay, "limits") && (appRoot.enableClaude && appRoot.claudeUsageOk)
            Layout.fillWidth: true; Layout.margins: Kirigami.Units.smallSpacing; spacing: Kirigami.Units.smallSpacing
            SectionHeader { text: i18n("Claude Usage") }
            GridLayout {
                Layout.alignment: Qt.AlignHCenter
                columns: 4
                columnSpacing: Kirigami.Units.largeSpacing
                rowSpacing: Kirigami.Units.smallSpacing
                MiniLimit { tickRef: appRoot.tick; pct: appRoot.claudeSessionPct; resetMs: appRoot.claudeSessionResetMs; severity: appRoot.claudeSessionSeverity; title: i18n("Session") }
                MiniLimit { tickRef: appRoot.tick; pct: appRoot.claudeWeekPct; resetMs: appRoot.claudeWeekResetMs; severity: appRoot.claudeWeekSeverity; title: i18n("Weekly") }
                MiniLimit { tickRef: appRoot.tick; pct: appRoot.claudeWeekSonnetPct; resetMs: appRoot.claudeWeekSonnetResetMs; title: i18n("Sonnet wk") }
                MiniLimit { tickRef: appRoot.tick; pct: appRoot.claudeWeekOpusPct; resetMs: appRoot.claudeWeekOpusResetMs; title: i18n("Opus wk") }
            }
        }

        // Aggregate Token Stats
        ColumnLayout {
            Layout.row: Lay.row(_lay, "stats", 0)
            visible: Lay.shown(_lay, "stats")
            Layout.fillWidth: true; Layout.margins: Kirigami.Units.smallSpacing; spacing: Kirigami.Units.smallSpacing
            SectionHeader { text: i18n("Total Tokens") }
            GridLayout {
                Layout.fillWidth: true
                columns: 3; columnSpacing: Kirigami.Units.smallSpacing; rowSpacing: Kirigami.Units.smallSpacing
                StatCard { label: i18n("Today"); value: Api.formatTokens(summaryTab.totalTokToday); accent: Kirigami.Theme.highlightColor; Layout.fillWidth: true }
                StatCard { label: i18n("Week"); value: Api.formatTokens(summaryTab.totalTokWeek); accent: Kirigami.Theme.positiveTextColor; Layout.fillWidth: true }
                StatCard { label: i18n("Month"); value: Api.formatTokens(summaryTab.totalTokMonth); accent: Kirigami.Theme.neutralTextColor; Layout.fillWidth: true }
            }
        }

        // Combined Tachometer
        Item {
            Layout.row: Lay.row(_lay, "tacho", 0)
            visible: Lay.shown(_lay, "tacho")
            Layout.fillWidth: true
            Layout.margins: Kirigami.Units.smallSpacing
            property real _tachoW: appRoot.onDesktop ? Kirigami.Units.gridUnit * 10 : Kirigami.Units.gridUnit * 8
            implicitHeight: _tachoW * 0.72

            Tachometer {
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent._tachoW
                height: parent._tachoW * 0.72
                value: summaryTab.combinedRate
                avgValue: summaryTab.combinedAvg
                maxValue: 300000000
                label: i18n("tok/h")
                innerValue: summaryTab.combinedOutputRate
                innerMaxValue: 500000
            }
        }

        // Per-provider breakdown
        ColumnLayout {
            Layout.row: Lay.row(_lay, "providers", 0)
            visible: Lay.shown(_lay, "providers")
            Layout.fillWidth: true; Layout.margins: Kirigami.Units.smallSpacing; spacing: Kirigami.Units.smallSpacing
            SectionHeader { text: i18n("Providers") }

            // Claude
            ProviderRow {
                visible: appRoot.enableClaude
                Layout.fillWidth: true
                providerName: "Claude"
                iconSource: Qt.resolvedUrl("../icons/claude.svg")
                tokToday: appRoot.tokInToday + appRoot.tokOutToday
                tokWeek: appRoot.tokInWeek + appRoot.tokOutWeek
                activeSessions: appRoot.activeSessions
                accentColor: Kirigami.Theme.highlightColor
                totalToday: summaryTab.totalTokToday
            }

            // agy (Google Antigravity)
            ProviderRow {
                visible: appRoot.enableAntigravity
                Layout.fillWidth: true
                providerName: "agy"
                iconSource: Qt.resolvedUrl("../icons/antigravity.png")
                tokToday: appRoot.agTokInToday + appRoot.agTokOutToday
                tokWeek: appRoot.agTokInWeek + appRoot.agTokOutWeek
                activeSessions: 0
                accentColor: Kirigami.Theme.neutralTextColor
                totalToday: summaryTab.totalTokToday
            }

            // OpenCode
            ProviderRow {
                visible: appRoot.enableOpenCode
                Layout.fillWidth: true
                providerName: "OpenCode"
                iconSource: Qt.resolvedUrl("../icons/opencode.svg")
                tokToday: appRoot.ocTokInToday + appRoot.ocTokOutToday
                tokWeek: appRoot.ocTokInWeek + appRoot.ocTokOutWeek
                activeSessions: appRoot.ocActiveSessions
                accentColor: Kirigami.Theme.linkColor
                totalToday: summaryTab.totalTokToday
            }

            // Pi
            ProviderRow {
                visible: appRoot.enablePi
                Layout.fillWidth: true
                providerName: "Pi"
                iconSource: Qt.resolvedUrl("../icons/pi.svg")
                tokToday: appRoot.piTokInToday + appRoot.piTokOutToday
                tokWeek: appRoot.piTokInWeek + appRoot.piTokOutWeek
                activeSessions: appRoot.piActiveSessions
                accentColor: Kirigami.Theme.visitedLinkColor
                totalToday: summaryTab.totalTokToday
            }
        }

        // Combined token history (sparse points from all providers; the chart
        // sums them per time bucket, so concatenating is enough)
        TokenHistory {
            Layout.row: Lay.row(_lay, "history", 0)
            visible: Lay.shown(_lay, "history")
            Layout.fillWidth: true
            Layout.margins: Kirigami.Units.smallSpacing
            points: {
                var all = []
                if (appRoot.enableClaude) all = all.concat(appRoot.finePoints)
                if (appRoot.enableAntigravity) all = all.concat(appRoot.agFinePoints)
                if (appRoot.enableOpenCode) all = all.concat(appRoot.ocFinePoints)
                if (appRoot.enablePi) all = all.concat(appRoot.piFinePoints)
                return all
            }
            windows: appRoot.chartWindowList
            layoutMode: appRoot.chartLayout
            chartHeight: appRoot.onDesktop ? Kirigami.Units.gridUnit * 8 : Kirigami.Units.gridUnit * 6
        }

        // Combined Daily Chart (merge by day, summing input/output)
        Item {
            Layout.row: Lay.row(_lay, "daily", 0)
            visible: Lay.shown(_lay, "daily") && (_mergedDaily.length > 0)
            Layout.fillWidth: true
            Layout.preferredHeight: appRoot.onDesktop ? Kirigami.Units.gridUnit * 8 : Kirigami.Units.gridUnit * 6
            Layout.margins: Kirigami.Units.smallSpacing

            property var _mergedDaily: {
                var sources = []
                if (appRoot.enableClaude) sources.push(appRoot.dailyTokens)
                if (appRoot.enableAntigravity) sources.push(appRoot.agDailyTokens)
                if (appRoot.enableOpenCode) sources.push(appRoot.ocDailyTokens)
                if (appRoot.enablePi) sources.push(appRoot.piDailyTokens)
                return mergeByKey(sources, "day")
            }

            ColumnLayout {
                anchors.fill: parent; spacing: Kirigami.Units.smallSpacing
                SectionHeader { text: i18n("Daily History") }
                DailyChart { Layout.fillWidth: true; Layout.fillHeight: true; chartData: parent.parent._mergedDaily }
            }
        }

        // Footer
        PlasmaComponents.Label {
            Layout.row: Lay.row(_lay, "footer", 0)
            visible: Lay.shown(_lay, "footer")
            text: { var d = new Date(); return i18n("Updated %1", d.toLocaleTimeString(Qt.locale(), Locale.ShortFormat)) }
            font.pointSize: Kirigami.Theme.smallFont.pointSize * 1.05; opacity: 0.25
            Layout.fillWidth: true; horizontalAlignment: Text.AlignRight; Layout.margins: Kirigami.Units.smallSpacing
        }
        Item { Layout.fillHeight: true; Layout.row: 9999 }
    }

    // ── MiniLimit: compact usage-limit ring with title + reset countdown ──
    component MiniLimit: Column {
        property int pct: 0         // percent USED (from the API)
        property double resetMs: 0
        property string title: ""
        property string severity: "normal"
        property int tickRef: 0

        visible: pct >= 0
        spacing: 2

        property color _col: severity === "critical" || pct >= 90 ? Kirigami.Theme.negativeTextColor
                           : severity === "warning" || pct >= 70 ? Kirigami.Theme.neutralTextColor
                           : Kirigami.Theme.positiveTextColor

        QuotaRing {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Kirigami.Units.gridUnit * 3.6; height: Kirigami.Units.gridUnit * 3.6
            used: parent.pct; limit: 100
            label: parent.pct + "%"
            ringColor: parent._col
            compact: true
        }
        PlasmaComponents.Label {
            anchors.horizontalCenter: parent.horizontalCenter
            text: parent.title
            font.pointSize: Kirigami.Theme.smallFont.pointSize * 0.85
            font.weight: Font.DemiBold
            opacity: 0.6
        }
        PlasmaComponents.Label {
            anchors.horizontalCenter: parent.horizontalCenter
            text: {
                var _t = parent.tickRef
                if (parent.resetMs <= 0) return ""
                var d = new Date(parent.resetMs)
                var diff = parent.resetMs - Date.now()
                if (diff <= 0) return i18n("renewing…")
                return diff < 86400000 ? Qt.formatTime(d, "hh:mm") : Qt.formatDateTime(d, "MMM d hh:mm")
            }
            font.pointSize: Kirigami.Theme.smallFont.pointSize * 0.75
            opacity: 0.4
        }
    }

    // ── ProviderRow: inline component for per-provider summary ──
    component ProviderRow: Rectangle {
        id: provRow
        property string providerName: ""
        property url iconSource: ""
        property double tokToday: 0
        property double tokWeek: 0
        property int activeSessions: 0
        property color accentColor: Kirigami.Theme.highlightColor
        property double totalToday: 1

        implicitHeight: provRowLayout.implicitHeight + Kirigami.Units.smallSpacing * 2
        radius: Kirigami.Units.cornerRadius
        color: Qt.rgba(accentColor.r, accentColor.g, accentColor.b, 0.06)
        border.width: 1
        border.color: Qt.rgba(accentColor.r, accentColor.g, accentColor.b, 0.12)

        // Usage proportion bar
        Rectangle {
            anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
            radius: parent.radius
            width: parent.width * Math.min(1.0, totalToday > 0 ? tokToday / totalToday : 0)
            color: Qt.rgba(accentColor.r, accentColor.g, accentColor.b, 0.06)
            Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
        }

        RowLayout {
            id: provRowLayout
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: Kirigami.Units.smallSpacing }
            spacing: Kirigami.Units.smallSpacing

            Image {
                source: provRow.iconSource
                Layout.preferredWidth: Kirigami.Units.iconSizes.smallMedium
                Layout.preferredHeight: Kirigami.Units.iconSizes.smallMedium
                sourceSize: Qt.size(width, height)
                opacity: 0.7
            }

            PlasmaComponents.Label {
                text: provRow.providerName
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                font.weight: Font.DemiBold
                Layout.fillWidth: true
            }

            // Active dot
            Rectangle {
                visible: provRow.activeSessions > 0
                width: 6; height: 6; radius: 3
                color: Kirigami.Theme.positiveTextColor
            }

            PlasmaComponents.Label {
                text: Api.formatTokens(provRow.tokToday)
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                font.weight: Font.DemiBold
                color: provRow.accentColor
            }

            PlasmaComponents.Label {
                text: "/" + Api.formatTokens(provRow.tokWeek) + "w"
                font.pointSize: Kirigami.Theme.smallFont.pointSize * 0.9
                opacity: 0.4
            }
        }
    }
}
