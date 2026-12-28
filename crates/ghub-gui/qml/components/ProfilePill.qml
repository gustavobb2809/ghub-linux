import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import org.ghublinux.gui

// Perfil ativo com o menu para trocar.
Rectangle {
    id: pill
    required property var backend
    readonly property var profileList: JSON.parse(backend.profilesJson)
    function openMenu() { if (visible) profileMenu.open() }
    function openMenuByKey() { if (visible) { viaKeyboard = true; profileMenu.open() } }
    function closeMenu() { profileMenu.close() }
    function menuItem() { return profileMenu.contentItem }
    radius: height / 2
    activeFocusOnTab: true
    Accessible.role: Accessible.ButtonMenu
    Accessible.name: "Perfil " + pill.backend.activeProfile
    // o menu aberto pelo teclado devolve o foco ao fechar; pelo mouse, não deixa anel
    property bool viaKeyboard: false
    Keys.onReturnPressed: pill.openMenuByKey()
    Keys.onSpacePressed: pill.openMenuByKey()
    Keys.onDownPressed: pill.openMenuByKey()
    FocusRing { target: pill; baseRadius: pill.height / 2 }
    color: pillArea.containsMouse ? Qt.lighter(Theme.raised, 1.12) : Theme.raised
    border.color: Theme.hi
    border.width: 1
    implicitWidth: pillRow.implicitWidth + 28 + 2
    implicitHeight: pillRow.implicitHeight + 16 + 2
    RowLayout {
        id: pillRow
        anchors.centerIn: parent
        spacing: 8
        Text { text: "Perfil"; color: Theme.muted; font.family: Theme.ui; font.pixelSize: 13 }
        Text { Layout.maximumWidth: 140; elide: Text.ElideRight; text: pill.backend.activeProfile; color: Theme.fg; font.family: Theme.ui; font.pixelSize: 13 }
        Glyph { d1: "M5 9.5l7 7 7-7"; color: Theme.fgDim; size: 12 }
    }
    MouseArea {
        id: pillArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: { pill.viaKeyboard = false; profileMenu.opened ? profileMenu.close() : profileMenu.open() }
    }
    Popup {
        id: profileMenu
        parent: pill
        y: pill.height + 6
        x: (pill.width - width) / 2
        margins: 8       // perto da borda, o menu se ajusta para caber
        width: Math.max(220, pill.width)
        padding: 6
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        focus: true
        // abre com o foco no perfil ativo; setas andam, Enter ativa, Esc fecha
        onOpened: {
            const i = Math.max(0, pill.profileList.indexOf(pill.backend.activeProfile))
            const it = menuRepeater.itemAt(i)
            if (it) it.forceActiveFocus(pill.viaKeyboard ? Qt.TabFocusReason : Qt.MouseFocusReason)
        }
        onClosed: {
            if (pill.viaKeyboard) pill.forceActiveFocus(Qt.TabFocusReason)
            pill.viaKeyboard = false
        }
        background: Rectangle { color: Theme.card; radius: 12; border.color: Theme.hi; border.width: 1 }
        contentItem: ColumnLayout {
            spacing: 2
            Repeater {
                id: menuRepeater
                model: pill.profileList
                delegate: Rectangle {
                    id: mi
                    required property string modelData
                    required property int index
                    readonly property bool active: modelData === pill.backend.activeProfile
                    Layout.fillWidth: true
                    implicitHeight: 36
                    radius: 8
                    activeFocusOnTab: true
                    Accessible.role: Accessible.MenuItem
                    Accessible.name: modelData + (active ? ", ativo" : "")
                    function choose() { pill.backend.activateProfile(mi.modelData); profileMenu.close() }
                    function focusAt(i) {
                        const it = menuRepeater.itemAt((i + menuRepeater.count) % menuRepeater.count)
                        if (it) it.forceActiveFocus(Qt.TabFocusReason)
                    }
                    Keys.onReturnPressed: choose()
                    Keys.onSpacePressed: choose()
                    Keys.onDownPressed: focusAt(index + 1)
                    Keys.onUpPressed: focusAt(index - 1)
                    color: active ? Theme.selection
                           : (miArea.containsMouse || activeFocus ? Theme.alpha(Theme.fg, 0.06) : "transparent")
                    FocusRing { target: mi; baseRadius: 8; anchors.margins: -1 }
                    RowLayout {
                        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                        spacing: 10
                        Rectangle { width: 8; height: 8; radius: 4; color: mi.active ? Theme.accent : Theme.border }
                        Text {
                            Layout.fillWidth: true
                            text: mi.modelData
                            elide: Text.ElideRight
                            color: mi.active ? Theme.fg : Theme.fg2
                            font.family: Theme.ui
                            font.pixelSize: 13
                        }
                        Text { visible: mi.active; text: "ativo"; color: Theme.muted; font.family: Theme.ui; font.pixelSize: 12 }
                    }
                    MouseArea {
                        id: miArea
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: mi.choose()
                    }
                }
            }
        }
    }
}
