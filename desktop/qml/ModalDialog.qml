pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Controls.Basic as Basic
import "Theme.js" as Theme

Basic.Dialog {
    id: modalDialog

    property bool reduceMotion: false

    modal: true

    Controls.Overlay.modal: Rectangle { color: Theme.scrim }

    background: Rectangle {
        radius: 12
        color: Theme.panel
        border.color: Theme.outline
    }

    enter: Transition {
        ParallelAnimation {
            NumberAnimation {
                property: "opacity"
                from: 0
                to: 1
                duration: modalDialog.reduceMotion ? 0 : Theme.quickMotion
                easing.type: Easing.OutQuad
            }
            NumberAnimation {
                property: "scale"
                from: 0.985
                to: 1
                duration: modalDialog.reduceMotion ? 0 : Theme.pageMotion
                easing.type: Easing.OutCubic
            }
        }
    }

    exit: Transition {
        NumberAnimation {
            property: "opacity"
            to: 0
            duration: modalDialog.reduceMotion ? 0 : Theme.quickMotion
            easing.type: Easing.InQuad
        }
    }
}
