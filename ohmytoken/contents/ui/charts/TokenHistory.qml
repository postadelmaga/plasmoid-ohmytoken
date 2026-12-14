import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents

import "../components"

// Token history charts for every configured lookback window.
// layoutMode "stacked": one chart per window; "tabs": one chart + window switcher.
ColumnLayout {
    id: history

    property var points: []              // sparse [[epoch_minute, input, output], ...]
    property int bucketMinutes: 5
    property var windows: [{ minutes: 720, label: "12h" }]
    property string layoutMode: "stacked"
    property real chartHeight: Kirigami.Units.gridUnit * 6

    property int selectedIndex: 0
    readonly property bool _tabs: layoutMode === "tabs" && windows.length > 1
    readonly property int _sel: Math.min(selectedIndex, windows.length - 1)

    spacing: Kirigami.Units.largeSpacing

    Repeater {
        model: history._tabs ? [history.windows[history._sel]] : history.windows

        ColumnLayout {
            required property var modelData
            Layout.fillWidth: true
            Layout.preferredHeight: history.chartHeight
            spacing: Kirigami.Units.smallSpacing

            SectionHeader {
                visible: !history._tabs
                text: modelData.label
            }

            RowLayout {
                visible: history._tabs
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                Repeater {
                    model: history._tabs ? history.windows : []
                    PlasmaComponents.ToolButton {
                        required property var modelData
                        required property int index
                        text: modelData.label
                        checkable: true
                        checked: index === history._sel
                        font.pointSize: Kirigami.Theme.smallFont.pointSize
                        onClicked: history.selectedIndex = index
                    }
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.leftMargin: Kirigami.Units.smallSpacing
                    height: 1
                    color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g,
                                   Kirigami.Theme.textColor.b, 0.1)
                }
            }

            HourlyChart {
                Layout.fillWidth: true
                Layout.fillHeight: true
                points: history.points
                bucketMinutes: history.bucketMinutes
                lookbackMinutes: modelData.minutes
            }
        }
    }
}
