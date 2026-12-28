import QtQuick
import QtQuick.Shapes
import org.ghublinux.gui

// Anel da bateria: trilho, arco do nível e, no centro, o conteúdo dado (o desenho do mouse).
// Desenho declarativo (Shapes): o arco só anima quando o nível muda; parado, nada roda.
Item {
    id: r
    default property alias content: center.data
    property int percent: -1          // -1 = sem leitura
    property string status: ""        // só para o leitor de tela
    property color tint: Theme.accent
    property int size: 96
    property int stroke: 8
    readonly property string percentText: percent < 0 ? "—" : percent + "%"
    property real fraction: percent < 0 ? 0 : Math.min(100, percent) / 100
    Behavior on fraction { NumberAnimation { duration: Theme.ms(450); easing.type: Easing.OutCubic } }
    implicitWidth: size
    implicitHeight: size
    Accessible.role: Accessible.Indicator
    Accessible.name: "Bateria " + percentText + (status !== "" ? ", " + status.toLowerCase() : "")

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: Theme.hi
            strokeWidth: r.stroke
            fillColor: "transparent"
            PathAngleArc {
                centerX: r.size / 2; centerY: r.size / 2
                radiusX: (r.size - r.stroke) / 2; radiusY: radiusX
                startAngle: 0; sweepAngle: 360
            }
        }
        ShapePath {
            strokeColor: r.fraction > 0 ? r.tint : "transparent"
            strokeWidth: r.stroke
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: r.size / 2; centerY: r.size / 2
                radiusX: (r.size - r.stroke) / 2; radiusY: radiusX
                startAngle: -90; sweepAngle: 360 * r.fraction
            }
        }
    }
    Item { id: center; anchors.fill: parent }
}
