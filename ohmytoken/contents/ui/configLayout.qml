import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

import "../code/layout.js" as Lay

// Simple layout editor: per tab, toggle and reorder the widget's sections.
KCM.SimpleKCM {
    id: page

    property string cfg_sectionLayout: ""

    property var _cfg: ({})
    property string _tab: Lay.TABS[0].id
    property bool _loaded: false

    ListModel { id: sectionsModel }

    function _reload() {
        sectionsModel.clear()
        var list = Lay.sectionList(_cfg, _tab)
        for (var i = 0; i < list.length; i++)
            sectionsModel.append({ sid: list[i].id, label: list[i].label, shown: list[i].visible })
    }

    function _save() {
        if (!_loaded) return
        var arr = []
        for (var i = 0; i < sectionsModel.count; i++) {
            var it = sectionsModel.get(i)
            arr.push({ id: it.sid, visible: it.shown })
        }
        var c = _cfg
        c[_tab] = arr
        _cfg = c
        cfg_sectionLayout = JSON.stringify(_cfg)
    }

    function _resetTab() {
        var c = _cfg
        delete c[_tab]
        _cfg = c
        cfg_sectionLayout = JSON.stringify(_cfg)
        _reload()
    }

    Component.onCompleted: {
        _cfg = Lay.parseConfig(cfg_sectionLayout)
        _reload()
        _loaded = true
    }

    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            QQC2.Label { text: i18n("Tab:") }
            QQC2.ComboBox {
                id: tabCombo
                model: Lay.TABS
                textRole: "label"
                valueRole: "id"
                onActivated: { page._tab = currentValue; page._reload() }
            }
            Item { Layout.fillWidth: true }
            QQC2.Button {
                icon.name: "edit-undo"
                text: i18n("Reset tab")
                onClicked: page._resetTab()
            }
        }

        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            opacity: 0.6
            font.pointSize: Kirigami.Theme.smallFont.pointSize
            text: i18n("Untick a section to hide it, use the arrows to change the order. Sections that have no data are hidden automatically.")
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            Repeater {
                model: sectionsModel

                QQC2.ItemDelegate {
                    id: rowDelegate
                    required property int index
                    required property string sid
                    required property string label
                    required property bool shown

                    Layout.fillWidth: true
                    hoverEnabled: true
                    down: false

                    contentItem: RowLayout {
                        spacing: Kirigami.Units.smallSpacing

                        QQC2.CheckBox {
                            checked: rowDelegate.shown
                            text: i18n(rowDelegate.label)
                            Layout.fillWidth: true
                            opacity: checked ? 1 : 0.6
                            onToggled: {
                                sectionsModel.setProperty(rowDelegate.index, "shown", checked)
                                page._save()
                            }
                        }
                        QQC2.ToolButton {
                            icon.name: "arrow-up"
                            enabled: rowDelegate.index > 0
                            QQC2.ToolTip.text: i18n("Move up")
                            QQC2.ToolTip.visible: hovered
                            onClicked: {
                                sectionsModel.move(rowDelegate.index, rowDelegate.index - 1, 1)
                                page._save()
                            }
                        }
                        QQC2.ToolButton {
                            icon.name: "arrow-down"
                            enabled: rowDelegate.index < sectionsModel.count - 1
                            QQC2.ToolTip.text: i18n("Move down")
                            QQC2.ToolTip.visible: hovered
                            onClicked: {
                                sectionsModel.move(rowDelegate.index, rowDelegate.index + 1, 1)
                                page._save()
                            }
                        }
                    }
                }
            }
        }
    }
}
