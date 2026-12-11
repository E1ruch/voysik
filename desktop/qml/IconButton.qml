import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Controls.Basic as Basic

Basic.Button {
    id: button

    required property string glyph
    property bool reduceMotion: false
    property bool busy: false
    property bool filled: false
    property color ink: "#a9bed1"
    property color accent: "#6ab4f4"
    property int hitSize: 34

    implicitWidth: hitSize
    implicitHeight: hitSize
    padding: 0
    hoverEnabled: true

    Accessible.name: text
    Controls.ToolTip.text: text
    Controls.ToolTip.visible: hovered && text.length > 0
    Controls.ToolTip.delay: 450

    background: Rectangle {
        radius: 8
        color: button.filled && button.enabled ? (button.down ? "#4c98d9" : button.hovered ? "#8fcbfc" : button.accent)
            : button.down ? "#344d63" : button.hovered ? "#25384a" : "transparent"
        border.width: button.visualFocus ? 2 : 0
        border.color: button.accent

        Behavior on color {
            enabled: !button.reduceMotion
            ColorAnimation { duration: 130 }
        }
    }

    contentItem: Item {
        IconGlyph {
            id: artwork
            anchors.centerIn: parent
            width: 18
            height: 18
            name: button.glyph
            ink: button.filled && button.enabled ? "#102437" : button.enabled || button.busy ? button.ink : "#607389"
            scale: button.reduceMotion || !button.enabled ? 1 : button.down ? 0.88 : button.hovered ? 1.13 : 1

            Behavior on scale {
                enabled: !button.reduceMotion
                ScaleAnimator { duration: 150; easing.type: Easing.OutCubic }
            }

            RotationAnimator {
                target: artwork
                running: button.busy && button.glyph === "reload" && !button.reduceMotion
                from: 0
                to: 360
                duration: 850
                loops: Animation.Infinite
                onStopped: artwork.rotation = 0
            }
        }
    }
}
