pragma ComponentBehavior: Bound
import QtQuick
import "Theme.js" as Theme

Item {
    id: mark
    implicitWidth: 42
    implicitHeight: 42
    property color ink: Theme.foreground
    property color face: Theme.action
    property real faceRadius: width * 0.26

    Rectangle {
        anchors.fill: parent
        radius: mark.faceRadius
        color: mark.face
    }
    Row {
        anchors.centerIn: parent
        spacing: mark.width * 0.052
        Repeater {
            model: [0.17, 0.32, 0.49, 0.36, 0.19]
            Rectangle {
                required property real modelData
                width: mark.width * 0.052
                height: mark.width * modelData
                y: (mark.width * 0.49 - height) / 2
                radius: width / 2
                color: mark.ink
            }
        }
    }
}
