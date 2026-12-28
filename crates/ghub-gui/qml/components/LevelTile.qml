import QtQuick
import QtQuick.Controls.Basic
import org.ghublinux.gui

// Bloco de um nível de DPI: valor grande e o número do nível. O ativo ganha o destaque.
AbstractButton {
    id: tile
    property int dpi: 0
    property int number: 1
    property bool on: false
    readonly property color fill: Theme.mix(Theme.accent, Theme.card, 0.84)
    readonly property color ink: Theme.legible(Theme.accent, fill, Theme.fg, 4.5)
    implicitHeight: 84
    implicitWidth: 80
    opacity: enabled ? 1 : 0.5
    scale: down ? 0.98 : 1
    Behavior on scale { NumberAnimation { duration: Theme.ms(90); easing.type: Easing.OutCubic } }
    focusPolicy: Qt.TabFocus
    HoverHandler { cursorShape: Qt.PointingHandCursor }
    Accessible.role: Accessible.RadioButton
    Accessible.name: "Nível " + number + ": " + dpi + " DPI"
    Accessible.checkable: true
    Accessible.checked: on
    Keys.onReturnPressed: clicked()
    background: Rectangle {
        radius: Theme.cardRadius
        color: tile.on ? tile.fill : tile.hovered && tile.enabled ? Qt.lighter(Theme.raised, 1.12) : Theme.raised
        border.color: tile.on ? Theme.accent : Theme.hi
        border.width: 1
        Behavior on color { ColorAnimation { duration: Theme.ms(140) } }
        FocusRing { target: tile; baseRadius: Theme.cardRadius }
    }
    contentItem: Item {
        Column {
            anchors.centerIn: parent
            spacing: 4
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: String(tile.dpi)
                color: tile.on ? Theme.fg : Theme.fg2
                font.family: Theme.ui
                font.pixelSize: 22
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: tile.on ? "Em uso" : "Nível " + tile.number
                color: tile.on ? tile.ink : Theme.muted
                font.family: Theme.ui
                font.pixelSize: 12
            }
        }
    }
}
