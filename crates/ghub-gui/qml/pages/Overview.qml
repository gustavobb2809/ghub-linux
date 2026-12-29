import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import org.ghublinux.gui

Item {
    id: page
    required property var backend
    readonly property bool asleep: backend.hasDevice && !backend.connected
    readonly property bool usable: backend.connected && backend.dpiCurrent > 0
    readonly property var levels: JSON.parse(backend.dpiLevelsJson)
    readonly property var profiles: JSON.parse(backend.profilesJson)
    readonly property var pollingOptions: JSON.parse(backend.pollingOptionsJson)
    // "1200 DPI", "lendo…" ou "—" dormindo ou sem mouse; nunca "0 DPI"
    readonly property string dpiShown: backend.hasDevice ? backend.dpiText : "—"

    Flickable {
        id: flick
        anchors.fill: parent
        contentWidth: width
        contentHeight: body.implicitHeight + 2 * Theme.pad
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar { }

        ColumnLayout {
            id: body
            x: Theme.pad; y: Theme.pad
            width: flick.width - 2 * Theme.pad
            spacing: Theme.gap

            Rectangle {
                Layout.fillWidth: true
                visible: page.backend.profileDiffers
                color: Theme.warnBg
                border.color: Theme.warn
                radius: 10
                implicitHeight: bannerRow.implicitHeight + 24
                RowLayout {
                    id: bannerRow
                    anchors { fill: parent; margins: 12 }
                    spacing: 12
                    Text {
                        Layout.fillWidth: true
                        text: page.backend.profileDiffText
                        color: Theme.fg
                        wrapMode: Text.WordWrap
                        font.family: Theme.ui
                        font.pixelSize: 13
                    }
                    PillButton {
                        text: "Aplicar perfil"
                        primary: true
                        enabled: page.backend.connected
                        onClicked: page.backend.applyProfileToDevice()
                    }
                }
            }

            Card {
                Layout.fillWidth: true
                heading: "DPI"
                subtitle: !page.backend.hasDevice ? "Conecte um mouse para ver os níveis."
                    : page.asleep ? "Mova o mouse para acordar e trocar o nível." : "Toque em um nível para usar agora."
                headerExtra: Text {
                    text: page.dpiShown
                    color: Theme.fg2
                    font.family: Theme.mono
                    font.pixelSize: 14
                    font.weight: Font.Medium
                }
                GridLayout {
                    Layout.fillWidth: true
                    columns: Math.max(1, page.levels.length)
                    columnSpacing: 12
                    uniformCellWidths: true
                    Repeater {
                        model: page.levels
                        delegate: LevelTile {
                            required property int index
                            required property int modelData
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            enabled: page.usable
                            dpi: modelData
                            number: index + 1
                            on: index === page.backend.activeLevel
                            onClicked: page.backend.selectLevel(index)
                        }
                    }
                }
            }

            Card {
                Layout.fillWidth: true
                heading: "Taxa de polling"
                subtitle: "Mais Hz = menos latência e mais consumo de bateria."
                Text {
                    visible: page.pollingOptions.length === 0
                    text: page.backend.hasDevice ? page.backend.pollingText : "—"
                    color: Theme.fg2
                    font.family: Theme.mono
                    font.pixelSize: 14
                }
                SegmentedControl {
                    visible: page.pollingOptions.length > 0
                    Layout.fillWidth: true
                    Layout.maximumWidth: implicitWidth
                    enabled: page.usable
                    name: "Taxa de polling"
                    mono: true
                    values: page.pollingOptions
                    current: page.backend.pollingHz
                    label: function (v) { return v === page.backend.pollingHz ? v + " Hz" : String(v) }
                    spoken: function (v) { return v + " Hz" }
                    onChosen: v => page.backend.setPolling(v)
                }
            }

            Card {
                Layout.fillWidth: true
                heading: "Perfis"
                Repeater {
                    model: page.profiles
                    delegate: Rectangle {
                        id: prow
                        required property string modelData
                        readonly property bool active: modelData === page.backend.activeProfile
                        Layout.fillWidth: true
                        implicitHeight: 40
                        radius: 9
                        color: active ? Theme.selection : (area.containsMouse ? Theme.alpha(Theme.fg, 0.05) : "transparent")
                        activeFocusOnTab: true
                        Accessible.role: Accessible.RadioButton
                        Accessible.name: "Perfil " + modelData
                        Accessible.checked: active
                        Keys.onReturnPressed: page.backend.activateProfile(prow.modelData)
                        Keys.onSpacePressed: page.backend.activateProfile(prow.modelData)
                        FocusRing { target: prow; baseRadius: 9; anchors.margins: -1 }
                        RowLayout {
                            anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                            spacing: 12
                            Rectangle { width: 8; height: 8; radius: 4; color: prow.active ? Theme.accent : Theme.border }
                            Text {
                                Layout.fillWidth: true
                                text: prow.modelData
                                elide: Text.ElideRight
                                color: prow.active ? Theme.fg : Theme.fg2
                                font.family: Theme.ui
                                font.pixelSize: 14
                            }
                            Text {
                                visible: prow.active
                                text: "ativo"
                                color: Theme.muted
                                font.family: Theme.ui
                                font.pixelSize: 12
                            }
                        }
                        MouseArea {
                            id: area
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: page.backend.activateProfile(prow.modelData)
                        }
                    }
                }
            }
        }
    }
}
