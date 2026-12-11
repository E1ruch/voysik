import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Controls.Basic as Basic
import "Theme.js" as Theme

Basic.Button {
    id: button

    required property string glyph
    property bool reduceMotion: false
    property bool busy: false
    property bool filled: false
    property color ink: Theme.icon
    property color accent: Theme.accent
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
        color: button.filled && button.enabled ? (button.down ? Theme.actionPressed : button.hovered ? Theme.actionHover : Theme.action)
            : button.down ? Theme.pressed : button.hovered ? Theme.hover : "transparent"
        border.width: button.visualFocus ? 1 : 0
        border.color: button.accent

        Behavior on color {
            enabled: !button.reduceMotion
            ColorAnimation { duration: Theme.quickMotion }
        }
    }

    contentItem: Item {
        IconGlyph {
            id: artwork
            anchors.centerIn: parent
            width: 18
            height: 18
            name: button.glyph
            ink: button.filled && button.enabled ? Theme.onAction : button.enabled || button.busy ? button.ink : Theme.mutedIcon
            scale: button.reduceMotion || !button.down ? 1 : 0.94

            Behavior on scale {
                enabled: !button.reduceMotion
                ScaleAnimator { duration: Theme.quickMotion; easing.type: Easing.OutCubic }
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
