import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic
import org.ghublinux.gui

ApplicationWindow {
    id: win
    width: 960; height: 660; minimumWidth: 600; minimumHeight: 480
    title: "ghub"
    visible: true
    color: Theme.bg
    font.family: Theme.ui

    property alias backend: backend
    property int currentIndex: 0
    readonly property int pageCount: 4
    readonly property bool disconnectedVisible: backend.daemonState === "stopped"
    readonly property bool connecting: backend.daemonState === "connecting"
    readonly property bool pagesVisible: !disconnectedVisible && !connecting
    readonly property var deviceList: backend.showDeviceSelector ? JSON.parse(backend.devicesJson) : []
    readonly property bool asleep: backend.hasDevice && !backend.connected
    // abaixo disto o painel do mouse vira uma faixa no topo
    readonly property bool compact: width < 780
    // o mouse selecionado já mostrou suporte a LED: dormindo, a aba Iluminação fica (desabilitada)
    // em vez de sumir e mudar a barra de abas
    property bool ledSeen: false
    readonly property bool ledTab: backend.ledSupported || (win.asleep && win.ledSeen)

    function goTo(i) { if (i >= 0 && i < pageCount) currentIndex = i }
    function sensitivityLevelCount() { return sensitivity.levelCount }
    function navTab(i) { return [nav0, nav1, nav2, nav3][i] }
    function lightingApplyEnabled() { return lighting.applyEnabled }
    function lightingSelect(e) { lighting.select(e) }
    function lightingApply() { lighting.apply() }
    function lightingBusyText() { return lighting.busyText() }
    function layoutReport() {
        // diagnóstico de geometria usado pelo smoke "layout"
        const logo = hero.logoItem()
        return {
            heroW: hero.width, heroH: hero.height, tabs: tabBar.visible ? tabBar.height : -1,
            tabsFit: tabRow.x + tabRow.width <= tabBar.width,
            main: mainCol.width, content: content.height, logoW: logo.width, logoH: logo.height
        }
    }
    function heroItem() { return hero }
    function sensitivityMinTrack() { return sensitivity.minTrackWidth() }
    function openProfileMenu() { hero.pillItem().openMenu() }
    function openProfileMenuByKey() { hero.pillItem().openMenuByKey() }
    function shellItem() { return shell }
    function menuItem() { return hero.pillItem().menuItem() }
    function closeProfileMenu() { hero.pillItem().closeMenu() }
    function sensitivityFieldText(i) { return sensitivity.fieldText(i) }
    function sensitivityRowError() { return sensitivity.rowError }
    function sensitivityUsable() { return sensitivity.usable }
    function sensitivityCommits() { return sensitivity.commits }
    function sensitivityRelease(i) { sensitivity.simulateRelease(i) }
    function sensitivityEdit(i, t) { sensitivity.simulateEdit(i, t) }
    function overviewDpiText() { return overview.visible ? overview.dpiShown : "" }

    Backend {
        id: backend
        onActivateRequested: { if (win.visibility === Window.Minimized) win.showNormal(); win.show(); win.raise(); win.requestActivate() }
        Component.onCompleted: backend.start()
    }

    // Cores do sistema: rice (colors.json, relido a cada 1,5 s se mudou), paleta Qt ou Gruvbox.
    ThemeSource {
        id: themeSource
        onColorsJsonChanged: Theme.setRice(colorsJson)
        Component.onCompleted: {
            Theme.fallback = fallback
            refresh()
            Theme.setRice(colorsJson)
        }
    }
    Timer { interval: 1500; repeat: true; running: themeSource.watching; onTriggered: themeSource.refresh() }

    // Atalhos: Ctrl+1/2/3 nas abas, Ctrl+, nas Configurações, Ctrl+P no perfil.
    Shortcut { sequence: "Ctrl+1"; enabled: win.pagesVisible; onActivated: win.goTo(0) }
    Shortcut { sequence: "Ctrl+2"; enabled: win.pagesVisible; onActivated: win.goTo(1) }
    Shortcut { sequence: "Ctrl+3"; enabled: win.pagesVisible && win.ledTab; onActivated: win.goTo(3) }
    Shortcut { sequence: "Ctrl+,"; enabled: win.pagesVisible; onActivated: win.goTo(2) }
    Shortcut { sequence: "Ctrl+P"; enabled: win.pagesVisible && backend.hasDevice; onActivated: win.openProfileMenuByKey() }

    // Sem suporte a LED a aba some; se estava nela, volta para a Visao geral.
    Connections {
        target: backend
        function onLedSupportedChanged() {
            if (backend.ledSupported) win.ledSeen = true
            else if (!win.asleep && win.currentIndex === 3) win.goTo(0)
        }
        function onSelectedDeviceChanged() { win.ledSeen = backend.ledSupported }
    }

    Rectangle {
        id: shell
        anchors.fill: parent
        color: Theme.bg

        HeroPanel {
            id: hero
            backend: win.backend
            compact: win.compact
            width: win.compact ? shell.width : Theme.heroWidth
            height: win.compact ? implicitHeight : shell.height
            showStatus: win.pagesVisible
            devices: win.deviceList
            warning: win.disconnectedVisible || win.asleep
            message: win.disconnectedVisible ? "Serviço ghubd parado"
                     : win.connecting ? "Conectando…"
                     : !backend.hasDevice ? "Nenhum mouse encontrado"
                     : win.asleep ? "Mova o mouse para acordar"
                     : backend.dpiText + (backend.pollingHz > 0 ? " · " + backend.pollingText : "")
        }

        ColumnLayout {
            id: mainCol
            anchors {
                fill: parent
                leftMargin: win.compact ? 0 : hero.width
                topMargin: win.compact ? hero.height : 0
            }
            spacing: 0

            Rectangle {
                id: tabBar
                visible: win.pagesVisible
                Layout.fillWidth: true
                Layout.preferredHeight: tabRow.implicitHeight + 1
                color: "transparent"
                Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 1; color: Theme.line }
                Row {
                    id: tabRow
                    x: Theme.pad - 16
                    spacing: 4
                    NavTab {
                        id: nav0
                        text: "Visão geral"
                        enabled: win.pagesVisible
                        checked: win.currentIndex === 0
                        onClicked: win.goTo(0)
                    }
                    NavTab {
                        id: nav1
                        text: "Sensibilidade"
                        enabled: win.pagesVisible
                        checked: win.currentIndex === 1
                        onClicked: win.goTo(1)
                    }
                    NavTab {
                        id: nav3
                        text: "Iluminação"
                        visible: win.ledTab
                        enabled: win.pagesVisible
                        checked: win.currentIndex === 3
                        onClicked: win.goTo(3)
                    }
                    // aviso do que vem depois: só quando sobra espaço
                    NavTab { text: "Botões"; enabled: false; badge: "v1.2"; visible: tabBar.width >= 720 }
                    NavTab {
                        id: nav2
                        text: "Configurações"
                        enabled: win.pagesVisible
                        checked: win.currentIndex === 2
                        onClicked: win.goTo(2)
                    }
                }
            }

            Item {
                id: content
                Layout.fillWidth: true
                Layout.fillHeight: true

                Disconnected {
                    anchors.fill: parent
                    backend: win.backend
                    visible: win.disconnectedVisible
                }
                Text {
                    anchors.centerIn: parent
                    visible: win.connecting
                    text: "Conectando…"
                    color: Theme.fgDim
                    font.family: Theme.ui
                    font.pixelSize: 18
                }
                StackLayout {
                    id: pages
                    anchors.fill: parent
                    visible: win.pagesVisible
                    currentIndex: win.currentIndex
                    onCurrentIndexChanged: pageFade.restart()
                    NumberAnimation { id: pageFade; target: pages; property: "opacity"; from: 0; to: 1; duration: Theme.ms(160); easing.type: Easing.OutCubic }
                    Overview { id: overview; backend: win.backend }
                    Sensitivity { id: sensitivity; backend: win.backend }
                    Settings { id: settings; backend: win.backend }
                    Lighting { id: lighting; backend: win.backend }
                }

                Toast {
                    anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter; bottomMargin: Theme.pad }
                    text: backend.lastError
                    onDismissed: backend.clearError()
                }
            }
        }
    }
}
