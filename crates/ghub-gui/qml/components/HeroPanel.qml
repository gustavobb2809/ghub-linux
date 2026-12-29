import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import org.ghublinux.gui

// Painel do mouse, sempre visível: desenho dentro do anel da bateria, nome, nível, o que está em
// uso e o perfil. Coluna à esquerda na janela larga; faixa no topo na estreita (`compact`).
Rectangle {
    id: hero
    required property var backend
    property bool compact: false
    property bool showStatus: true       // falso com o serviço parado ou ainda conectando
    property string message: ""          // linha abaixo do nível
    property bool warning: false
    property var devices: []             // só com 2 ou mais mouses há o que escolher
    readonly property bool live: showStatus && backend.hasDevice && backend.connected
    readonly property bool charging: live && backend.batteryState === "charging"
    readonly property bool full: live && backend.batteryState === "full"
    readonly property string percentText: ring.percentText
    readonly property string statusLabel: !showStatus || !backend.hasDevice ? ""
        : !backend.connected ? "Dormindo"
        : charging ? "Carregando"
        : full ? "Cheia"
        : backend.batteryLow ? "Baixa" : ""
    readonly property color tint: !live ? Theme.border
        : charging ? Theme.aqua
        : full ? Theme.good
        : backend.batteryLow ? Theme.bad
        : Theme.accent
    // na coluna: espaço reservado ao logo e à borda de baixo, e o que sobra para o anel
    readonly property int topRoom: brand.y + brand.height + 8
    readonly property int bottomRoom: 16
    readonly property int ringRoom: height - topRoom - bottomRoom - info.implicitHeight
        - (actions.visible ? actions.implicitHeight + grid.rowSpacing : 0) - grid.rowSpacing
    function pillItem() { return profilePill }
    function logoItem() { return brand }
    function artItem() { return art }
    // o conteúdo não passa por cima do logo nem sai por baixo
    function contentFits() {
        return grid.y >= (compact ? 0 : brand.y + brand.height) && grid.y + grid.height <= height
    }

    color: Theme.bgHard
    implicitHeight: compact ? grid.implicitHeight + 32 : 0

    // três pulsos ao começar a carregar e a cada ponto ganho; nunca em laço
    function startPulse() { if (charging && !Theme.reducedMotion) pulse.restart() }
    onChargingChanged: startPulse()
    Connections {
        target: hero.backend
        function onBatteryPercentChanged() { hero.startPulse() }
    }

    Logo {
        id: brand
        objectName: "logo"
        visible: !hero.compact
        x: 22; y: 20
        symbolSize: 30
    }

    GridLayout {
        id: grid
        anchors {
            left: parent.left; right: parent.right
            leftMargin: 24; rightMargin: 24
            verticalCenter: parent.verticalCenter
            verticalCenterOffset: hero.compact ? 0 : (hero.topRoom - hero.bottomRoom) / 2
        }
        columns: hero.compact ? 3 : 1
        columnSpacing: 20
        rowSpacing: 20

        BatteryRing {
            id: ring
            Layout.alignment: Qt.AlignCenter
            size: hero.compact ? 112 : Math.max(88, Math.min(236, hero.width - 48, hero.ringRoom))
            stroke: size < 160 ? 6 : 9
            percent: hero.showStatus && hero.backend.hasDevice ? hero.backend.batteryPercent : -1
            status: hero.statusLabel
            tint: hero.tint

            // luz atrás do mouse, na cor do estado
            Shape {
                id: glow
                anchors.fill: parent
                opacity: hero.live ? 0.55 : 0
                ShapePath {
                    strokeColor: "transparent"; strokeWidth: 0
                    fillGradient: RadialGradient {
                        centerX: ring.size / 2; centerY: ring.size / 2; centerRadius: ring.size / 2 - ring.stroke
                        focalX: centerX; focalY: centerY
                        GradientStop { position: 0; color: Theme.alpha(hero.tint, 0.38) }
                        GradientStop { position: 1; color: Theme.alpha(hero.tint, 0) }
                    }
                    PathAngleArc {
                        centerX: ring.size / 2; centerY: ring.size / 2
                        radiusX: ring.size / 2 - ring.stroke; radiusY: radiusX
                        startAngle: 0; sweepAngle: 360
                    }
                }
                SequentialAnimation {
                    id: pulse
                    loops: 3
                    NumberAnimation { target: glow; property: "opacity"; to: 1; duration: 500; easing.type: Easing.OutCubic }
                    NumberAnimation { target: glow; property: "opacity"; to: 0.55; duration: 700; easing.type: Easing.InOutQuad }
                    onFinished: glow.opacity = Qt.binding(() => hero.live ? 0.55 : 0)
                }
            }
            MouseArt {
                id: art
                anchors.centerIn: parent
                anchors.verticalCenterOffset: ring.size * 0.02
                maxWidth: ring.size * 0.6
                maxHeight: ring.size * 0.7
                on: hero.live
                plugged: hero.charging || hero.full
                cableColor: hero.tint
                // do topo do mouse (y = 8) até a borda interna do anel
                cableLength: (ring.size * 0.17 - ring.stroke) / k + 8
                levelCount: hero.live ? JSON.parse(hero.backend.dpiLevelsJson).length : 0
                activeLevel: hero.backend.activeLevel
            }
        }

        ColumnLayout {
            id: info
            Layout.fillWidth: true
            spacing: hero.compact ? 2 : 6
            Text {
                Layout.fillWidth: true
                horizontalAlignment: hero.compact ? Text.AlignLeft : Text.AlignHCenter
                visible: hero.backend.hasDevice
                text: hero.backend.deviceName
                elide: Text.ElideRight
                color: hero.compact ? Theme.fg : Theme.fg2
                font.family: Theme.ui
                font.pixelSize: 15
                font.weight: Font.DemiBold
            }
            RowLayout {
                Layout.alignment: hero.compact ? Qt.AlignLeft : Qt.AlignHCenter
                visible: hero.showStatus && hero.backend.hasDevice
                spacing: 12
                Text {
                    visible: hero.backend.batteryPercent >= 0
                    text: ring.percentText
                    color: !hero.live ? Theme.muted : hero.backend.batteryLow ? Theme.badText : Theme.fg
                    font.family: Theme.ui
                    font.pixelSize: hero.compact ? 28 : 44
                    font.weight: Font.DemiBold
                    font.features: { "tnum": 1 }
                }
                Tag {
                    visible: hero.statusLabel !== ""
                    text: hero.statusLabel
                    tint: !hero.live ? Theme.muted : hero.charging ? Theme.aqua : hero.full ? Theme.good : Theme.badText
                    edge: !hero.live ? Theme.hi : hero.charging ? Theme.aquaDark : hero.full ? Theme.goodDark : Theme.bad
                }
            }
            Text {
                Layout.fillWidth: true
                horizontalAlignment: hero.compact ? Text.AlignLeft : Text.AlignHCenter
                text: hero.message
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
                color: hero.warning ? Theme.warn : Theme.muted
                font.family: Theme.ui
                font.pixelSize: 13
            }
        }

        ColumnLayout {
            id: actions
            Layout.alignment: hero.compact ? Qt.AlignRight | Qt.AlignVCenter : Qt.AlignHCenter
            Layout.preferredWidth: hero.compact ? 190 : hero.width - 48
            visible: hero.showStatus && hero.backend.hasDevice
            spacing: 10
            ProfilePill {
                id: profilePill
                Layout.alignment: hero.compact ? Qt.AlignRight : Qt.AlignHCenter
                backend: hero.backend
            }
            ColumnLayout {
                Layout.fillWidth: true
                visible: hero.devices.length > 1
                spacing: 4
                Repeater {
                    model: hero.devices
                    delegate: SideEntry {
                        required property var modelData
                        Layout.fillWidth: true
                        text: modelData.name
                        checked: modelData.id === hero.backend.selectedDevice
                        topPadding: 6; bottomPadding: 6
                        implicitHeight: 34
                        glyph1: "M12 3c-3.5 0-6 2.6-6 6v6c0 3.4 2.5 6 6 6s6-2.6 6-6V9c0-3.4-2.5-6-6-6z"
                        glyph2: "M12 3v7"
                        glyphColor: checked ? Theme.accentText : Theme.muted
                        onClicked: if (!checked) hero.backend.selectDevice(modelData.id)
                    }
                }
            }
        }
    }
}
