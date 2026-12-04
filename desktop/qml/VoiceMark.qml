import QtQuick

Item {
    id: mark
    implicitWidth: 42
    implicitHeight: 42
    property color ink: "#102437"
    property color face: "#6ab4f4"

    Rectangle {
        anchors.fill: parent
        radius: width * 0.26
        color: mark.face
    }
    Row {
        anchors.centerIn: parent
        spacing: mark.width * 0.052
        Repeater {
            model: [0.17, 0.32, 0.49, 0.36, 0.19]
            Rectangle {
                required property real modelData
                width: mark.width * 0.066
                height: mark.width * modelData
                y: (mark.width * 0.49 - height) / 2
                radius: width / 2
                color: mark.ink
            }
        }
    }
}
