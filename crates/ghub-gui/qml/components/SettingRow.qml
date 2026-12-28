import QtQuick
import QtQuick.Layouts
import org.ghublinux.gui

// Linha de configuracao (.row do mock): borda superior 1px, titulo + legenda e controle a direita.
Item {
    id: row
    property string text: ""
    property string note: ""
    property string icon: ""             // traçado SVG 24x24, opcional
    property bool lit: false             // ícone no destaque (a opção está ligada)
    default property alias trailing: right.data
    Layout.fillWidth: true
    implicitHeight: inner.implicitHeight + 24 + 1
    Rectangle { anchors { left: parent.left; right: parent.right; top: parent.top } height: 1; color: Theme.line }
    RowLayout {
        id: inner
        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; verticalCenterOffset: 0.5 }
        spacing: 16
        Rectangle {
            visible: row.icon !== ""
            implicitWidth: 36; implicitHeight: 36; radius: 10
            color: row.lit ? Theme.selection : Theme.raised
            Behavior on color { ColorAnimation { duration: Theme.ms(140) } }
            Glyph { anchors.centerIn: parent; size: 20; d1: row.icon; color: row.lit ? Theme.accentText : Theme.muted }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            Text {
                Layout.fillWidth: true
                text: row.text
                elide: Text.ElideRight
                color: Theme.fg
                font.family: Theme.ui
                font.pixelSize: 14
            }
            Text {
                visible: row.note !== ""
                Layout.fillWidth: true
                text: row.note
                elide: Text.ElideRight
                color: Theme.muted
                font.family: Theme.ui
                font.pixelSize: 12
            }
        }
        RowLayout { id: right; spacing: 8 }
    }
}
