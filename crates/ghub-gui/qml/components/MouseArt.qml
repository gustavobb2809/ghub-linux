import QtQuick
import QtQuick.Shapes
import org.ghublinux.gui

// Ilustração do mouse (viewBox 220x340), em traçados SVG com as cores do tema. Mostra o estado:
//   dormindo: apagado e sem destaque; carregando: o cabo entra por cima, na cor da carga;
//   nível de DPI: luzes abaixo da roda, a do nível ativo acesa.
// As animações só rodam na troca de estado e terminam sozinhas: parado, não gera quadros.
Item {
    id: art
    property real maxWidth: 250
    property real maxHeight: 386
    property bool on: true
    property bool plugged: false
    property color cableColor: Theme.aqua
    property real cableLength: 70        // unidades do desenho acima do mouse
    property int levelCount: 0
    property int activeLevel: 0
    // Falso quando outra coisa (ex.: a previa do LED) desenha o logo por cima.
    property bool showLogo: true
    readonly property real k: Math.min(maxWidth / 220, maxHeight / 340)
    readonly property color trim: art.on ? Theme.accent : Theme.border
    readonly property color shell: Theme.mix(Theme.raised, Theme.fg, 0.05)
    readonly property color shellTop: Theme.mix(Theme.raised, Theme.fg, 0.22)
    readonly property color pad: Theme.mix(Theme.bgHard, Theme.raised, 0.35)
    implicitWidth: 220 * k
    implicitHeight: 340 * k
    opacity: art.on ? 1 : 0.55
    Behavior on opacity { NumberAnimation { duration: Theme.ms(300); easing.type: Easing.OutCubic } }

    Item {
        width: 220; height: 340
        scale: art.k
        transformOrigin: Item.TopLeft

        // cabo de carga, atrás do mouse; desce até encaixar
        Item {
            id: cable
            readonly property bool shown: art.on && art.plugged
            width: 220; height: 340
            y: shown ? 0 : -24
            opacity: shown ? 1 : 0
            visible: opacity > 0
            Behavior on y { NumberAnimation { duration: Theme.ms(300); easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: Theme.ms(200); easing.type: Easing.OutCubic } }
            Rectangle {
                x: 103; y: 8 - art.cableLength
                width: 14; height: art.cableLength
                color: art.cableColor
            }
            Rectangle {
                x: 92; y: -22
                width: 36; height: 38
                radius: 6
                color: art.pad
                border.color: art.cableColor
                border.width: 3
            }
        }

        Shape {
            width: 220; height: 340
            preferredRendererType: Shape.CurveRenderer
            // botões laterais
            ShapePath {
                strokeColor: Theme.border; strokeWidth: 1.5; fillColor: art.pad
                PathSvg { path: "M19 150h9v36h-9a5 5 0 0 1 -5 -5v-26a5 5 0 0 1 5 -5zM19 194h9v36h-9a5 5 0 0 1 -5 -5v-26a5 5 0 0 1 5 -5z" }
            }
            // corpo
            ShapePath {
                strokeColor: Theme.border; strokeWidth: 2
                fillGradient: LinearGradient {
                    x1: 60; y1: 8; x2: 150; y2: 332
                    GradientStop { position: 0; color: art.shellTop }
                    GradientStop { position: 1; color: art.shell }
                }
                PathSvg { path: "M110 8C60 8 24 44 24 110v120c0 60 36 102 86 102s86-42 86-102V110C196 44 160 8 110 8z" }
            }
            // divisão dos botões principais
            ShapePath {
                strokeColor: art.pad; strokeWidth: 4; fillColor: "transparent"
                PathSvg { path: "M110 9v130M26 128Q110 150 194 128" }
            }
            // calha da roda
            ShapePath {
                strokeColor: Theme.border; strokeWidth: 1.5; fillColor: art.pad
                PathSvg { path: "M110 46a16 16 0 0 1 16 16v38a16 16 0 0 1 -32 0v-38a16 16 0 0 1 16 -16z" }
            }
            // roda, na cor de destaque
            ShapePath {
                strokeColor: "transparent"; strokeWidth: 0; fillColor: art.trim
                PathSvg { path: "M110 58a8 8 0 0 1 8 8v30a8 8 0 0 1 -16 0v-30a8 8 0 0 1 8 -8z" }
            }
            ShapePath {
                strokeColor: art.pad; strokeWidth: 2; fillColor: "transparent"
                PathSvg { path: "M103 72h14M103 81h14M103 90h14" }
            }
            // logo
            ShapePath {
                strokeColor: art.trim; strokeWidth: art.showLogo ? 4 : -1
                fillColor: art.showLogo ? Theme.alpha(art.trim, 0.16) : "transparent"
                PathSvg { path: "M92 236a18 18 0 1 0 36 0a18 18 0 1 0 -36 0z" }
            }
        }

        // níveis de DPI
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 162
            spacing: 7
            visible: art.levelCount > 1
            Repeater {
                model: art.levelCount
                delegate: Rectangle {
                    required property int index
                    width: 10; height: 10; radius: 5
                    color: art.on && index === art.activeLevel ? Theme.accent : art.pad
                    border.color: art.on && index === art.activeLevel ? Theme.accent : Theme.border
                    border.width: 1.5
                    Behavior on color { ColorAnimation { duration: Theme.ms(180) } }
                }
            }
        }
    }
}
