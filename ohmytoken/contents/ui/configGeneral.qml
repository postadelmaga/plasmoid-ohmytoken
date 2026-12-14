import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

import "../code/formatters.js" as Api

// SimpleKCM makes the page scrollable (a plain Item root clips overflowing content)
KCM.SimpleKCM {
    id: configGeneral

    property alias cfg_refreshInterval: refreshSlider.value
    property alias cfg_showCosts: showCostsCheck.checked
    property alias cfg_monthlyBudget: budgetSpinBox.value
    property alias cfg_dailyInputLimitM: inputLimitSpinBox.value
    property alias cfg_dailyOutputLimitM: outputLimitSpinBox.value
    property alias cfg_geminiApiKey: geminiKeyField.text
    property string cfg_compactStyle: "ring"
    property alias cfg_enableClaude: enableClaudeCheck.checked
    property alias cfg_enableAntigravity: enableAntigravityCheck.checked
    property alias cfg_enableGeminiApi: enableGeminiApiCheck.checked
    property alias cfg_enableOpenCode: enableOpenCodeCheck.checked
    property alias cfg_enablePi: enablePiCheck.checked
    property string cfg_chartWindows: "12h"
    property string cfg_chartLayout: "stacked"

    // Editable list of chart windows, kept in sync with cfg_chartWindows ("12h,3d,...")
    readonly property var _units: [
        { value: "m", text: i18n("minutes") },
        { value: "h", text: i18n("hours") },
        { value: "d", text: i18n("days") },
        { value: "w", text: i18n("weeks") }
    ]
    ListModel { id: windowsModel }
    property bool _loaded: false
    function _unitIndex(u) {
        for (var i = 0; i < _units.length; i++) if (_units[i].value === u) return i
        return 1
    }
    function _syncToCfg() {
        if (!_loaded) return
        var parts = []
        for (var i = 0; i < windowsModel.count; i++) {
            var w = windowsModel.get(i)
            parts.push(w.value + w.unit)
        }
        cfg_chartWindows = parts.join(",")
    }
    Component.onCompleted: {
        var list = Api.parseChartWindows(cfg_chartWindows)
        for (var i = 0; i < list.length; i++)
            windowsModel.append({ value: list[i].value, unit: list[i].unit })
        _loaded = true
    }

    Kirigami.FormLayout {

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Services")
        }

        QQC2.CheckBox {
            id: enableClaudeCheck
            Kirigami.FormData.label: i18n("Claude Code:")
            text: i18n("Monitor ~/.claude/ usage")
        }

        QQC2.CheckBox {
            id: enableAntigravityCheck
            Kirigami.FormData.label: i18n("agy:")
            text: i18n("Google Antigravity — usage via language server")
        }

        QQC2.CheckBox {
            id: enableGeminiApiCheck
            Kirigami.FormData.label: i18n("Gemini API:")
            text: i18n("Check rate limits (requires API key)")
        }

        QQC2.CheckBox {
            id: enablePiCheck
            Kirigami.FormData.label: i18n("Pi:")
            text: i18n("Monitor ~/.pi/agent/ usage")
        }

        QQC2.CheckBox {
            id: enableOpenCodeCheck
            Kirigami.FormData.label: i18n("OpenCode:")
            text: i18n("Monitor ~/.local/share/opencode/ usage")
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Display")
        }

        QQC2.Slider {
            id: refreshSlider
            Kirigami.FormData.label: i18n("Refresh every %1s", Math.round(value))
            from: 60
            to: 900
            stepSize: 30
            Layout.fillWidth: true
        }

        QQC2.ComboBox {
            id: compactStyleCombo
            Kirigami.FormData.label: i18n("Panel indicator:")
            model: [
                { value: "ring", text: i18n("Quota ring") },
                { value: "tacho", text: i18n("Tachometer") }
            ]
            textRole: "text"
            valueRole: "value"
            currentIndex: cfg_compactStyle === "tacho" ? 1 : 0
            onActivated: cfg_compactStyle = currentValue
        }

        ColumnLayout {
            Kirigami.FormData.label: i18n("Token history charts:")
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Repeater {
                model: windowsModel
                RowLayout {
                    required property int index
                    required property int value
                    required property string unit
                    spacing: Kirigami.Units.smallSpacing

                    QQC2.Label { text: i18n("Last") }
                    QQC2.SpinBox {
                        from: 1; to: 999
                        value: parent.value
                        onValueModified: { windowsModel.setProperty(parent.index, "value", value); configGeneral._syncToCfg() }
                    }
                    QQC2.ComboBox {
                        model: configGeneral._units
                        textRole: "text"
                        valueRole: "value"
                        currentIndex: configGeneral._unitIndex(parent.unit)
                        onActivated: { windowsModel.setProperty(parent.index, "unit", currentValue); configGeneral._syncToCfg() }
                    }
                    QQC2.ToolButton {
                        icon.name: "list-remove"
                        enabled: windowsModel.count > 1
                        QQC2.ToolTip.text: i18n("Remove chart")
                        QQC2.ToolTip.visible: hovered
                        onClicked: { windowsModel.remove(parent.index); configGeneral._syncToCfg() }
                    }
                }
            }

            QQC2.Button {
                icon.name: "list-add"
                text: i18n("Add chart")
                onClicked: {
                    var last = windowsModel.count > 0 ? windowsModel.get(windowsModel.count - 1) : null
                    windowsModel.append(last && last.unit === "h" ? { value: 3, unit: "d" } : { value: 7, unit: "d" })
                    configGeneral._syncToCfg()
                }
            }

            QQC2.Label {
                text: i18n("Each chart shows token usage over its lookback window (min 30 minutes, max 31 days).")
                font.pointSize: Kirigami.Theme.smallFont.pointSize
                opacity: 0.6
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18n("Chart layout:")
            enabled: windowsModel.count > 1
            model: [
                { value: "stacked", text: i18n("Show all charts") },
                { value: "tabs", text: i18n("One chart with switcher") }
            ]
            textRole: "text"
            valueRole: "value"
            currentIndex: cfg_chartLayout === "tabs" ? 1 : 0
            onActivated: cfg_chartLayout = currentValue
        }

        QQC2.CheckBox {
            id: showCostsCheck
            Kirigami.FormData.label: i18n("Show costs:")
            text: i18n("Display estimated cost info")
        }

        QQC2.SpinBox {
            id: budgetSpinBox
            Kirigami.FormData.label: i18n("Monthly budget ($):")
            from: 1
            to: 10000
            stepSize: 10
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Claude")
        }

        QQC2.Label {
            text: i18n("Tier auto-detected from ~/.claude/.credentials.json")
            wrapMode: Text.Wrap
            opacity: 0.6
            Layout.fillWidth: true
        }

        QQC2.SpinBox {
            id: inputLimitSpinBox
            Kirigami.FormData.label: i18n("Daily input limit (M tokens):")
            from: 0
            to: 9999
            stepSize: 10
        }

        QQC2.SpinBox {
            id: outputLimitSpinBox
            Kirigami.FormData.label: i18n("Daily output limit (M tokens):")
            from: 0
            to: 9999
            stepSize: 1
        }

        QQC2.Label {
            text: i18n("0 = auto-detect from tier. Override if limits seem wrong.")
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.6
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Gemini")
        }

        QQC2.TextField {
            id: geminiKeyField
            Kirigami.FormData.label: i18n("Gemini API Key:")
            placeholderText: "AIzaSy..."
            echoMode: TextInput.Password
            Layout.fillWidth: true
        }

        QQC2.Label {
            text: i18n("Get your key at ai.google.dev. Used to check rate limits.")
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            opacity: 0.6
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }
    }
}
