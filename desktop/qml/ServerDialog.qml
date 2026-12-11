pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import QtQuick.Controls.Basic as Basic
import "Theme.js" as Theme

ModalDialog {
    id: dialog

    enum Page { Welcome, Create, Join }

    required property var communities
    property int page: ServerDialog.Welcome

    readonly property bool welcome: page === ServerDialog.Welcome
    readonly property bool joining: page === ServerDialog.Join
    readonly property bool busy: communities.actionBusy
    readonly property color foreground: Theme.foreground
    readonly property color secondary: Theme.secondary
    readonly property color accent: Theme.accent
    readonly property color outline: Theme.outline

    objectName: "serverDialog"
    title: welcome ? qsTr("Создай свой сервер")
        : joining ? qsTr("Присоединиться к серверу") : qsTr("Дай серверу имя")
    header: null
    anchors.centerIn: parent
    width: Math.min(436, parent.width - 32)
    padding: 22
    closePolicy: busy ? Controls.Popup.NoAutoClose : Controls.Popup.CloseOnEscape

    function navigate(nextPage) {
        const previousPage = page
        communities.clearActionError()
        page = nextPage
        if (welcome) {
            if (previousPage === ServerDialog.Join)
                openJoin.forceActiveFocus()
            else
                openCreate.forceActiveFocus()
        } else if (joining) {
            inviteInput.forceActiveFocus()
        } else {
            nameInput.forceActiveFocus()
        }

        if (!reduceMotion)
            pageReveal.restart()
    }

    function submit() {
        if (welcome || !confirm.enabled)
            return
        if (joining)
            communities.acceptInvite(inviteInput.text)
        else
            communities.createCommunity(nameInput.text)
    }

    onAboutToShow: communities.clearActionError()
    onOpened: {
        if (welcome)
            openCreate.forceActiveFocus()
    }
    onClosed: {
        pageReveal.stop()
        content.opacity = 1
        pageShift.y = 0
        page = ServerDialog.Welcome
        nameInput.clear()
        inviteInput.clear()
    }
    onReduceMotionChanged: {
        if (reduceMotion) {
            pageReveal.stop()
            content.opacity = 1
            pageShift.y = 0
        }
    }

    Connections {
        target: dialog.communities
        enabled: dialog.visible && !dialog.welcome
        function onActionSucceeded() { dialog.close() }
    }

    component Copy: Text {
        Layout.fillWidth: true
        textFormat: Text.PlainText
        color: dialog.secondary
        font.pixelSize: 13
        wrapMode: Text.Wrap
        lineHeight: 1.16
    }

    component FormField: Basic.TextField {
        id: field
        Layout.fillWidth: true
        Layout.preferredHeight: 41
        enabled: !dialog.busy
        selectByMouse: true
        leftPadding: 11
        rightPadding: 11
        color: dialog.foreground
        placeholderTextColor: dialog.secondary
        selectionColor: Theme.selection
        font.pixelSize: 14
        background: Rectangle {
            radius: 8
            color: Theme.background
            border.width: 1
            border.color: field.activeFocus ? dialog.accent : dialog.outline
        }
        onAccepted: dialog.submit()
    }

    component DialogButton: Basic.Button {
        id: button

        required property string glyph
        property bool primary: false
        property bool working: false

        implicitWidth: Math.max(108, labelRow.implicitWidth + 32)
        implicitHeight: 40
        padding: 0
        hoverEnabled: true

        background: Rectangle {
            radius: 9
            color: !button.enabled ? Theme.hover
                : button.primary ? (button.down ? Theme.actionPressed : button.hovered ? Theme.actionHover : Theme.action)
                : button.down ? Theme.pressed : button.hovered ? Theme.hover : Theme.surface
            border.width: 1
            border.color: button.visualFocus ? Theme.accent
                : button.primary && button.enabled ? "transparent" : dialog.outline

            Behavior on color {
                enabled: !dialog.reduceMotion
                ColorAnimation { duration: Theme.quickMotion }
            }
        }

        contentItem: Item {
            Row {
                id: labelRow
                anchors.centerIn: parent
                spacing: 8

                IconGlyph {
                    id: buttonIcon
                    anchors.verticalCenter: parent.verticalCenter
                    width: 18
                    height: width
                    name: button.working ? "reload" : button.glyph
                    ink: label.color
                    scale: dialog.reduceMotion || !button.down ? 1 : 0.94

                    Behavior on scale {
                        enabled: !dialog.reduceMotion
                        ScaleAnimator { duration: Theme.quickMotion; easing.type: Easing.OutCubic }
                    }

                    RotationAnimator {
                        target: buttonIcon
                        running: button.working && !dialog.reduceMotion
                        from: 0
                        to: 360
                        duration: 850
                        loops: Animation.Infinite
                        onStopped: buttonIcon.rotation = 0
                    }
                }
                Text {
                    id: label
                    anchors.verticalCenter: parent.verticalCenter
                    text: button.text
                    color: !button.enabled ? dialog.secondary : button.primary ? Theme.onAction : dialog.foreground
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    Accessible.ignored: true
                }
            }
        }
    }

    contentItem: ColumnLayout {
        id: content
        spacing: 12

        transform: Translate { id: pageShift }

        ParallelAnimation {
            id: pageReveal

            OpacityAnimator {
                target: content
                from: 0.86
                to: 1
                duration: Theme.pageMotion
                easing.type: Easing.OutCubic
            }

            NumberAnimation {
                target: pageShift
                property: "y"
                from: 5
                to: 0
                duration: Theme.pageMotion
                easing.type: Easing.OutCubic
            }
        }

        RowLayout {
            Layout.fillWidth: true

            Rectangle {
                Layout.preferredWidth: 48
                Layout.preferredHeight: 48
                radius: 13
                color: Theme.selection
                border.color: Theme.outline

                IconGlyph {
                    anchors.centerIn: parent
                    width: 25
                    height: width
                    name: dialog.joining ? "link" : dialog.welcome ? "invite" : "add"
                    ink: Theme.accent
                }
            }

            Item { Layout.fillWidth: true }
            IconButton {
                objectName: "closeServerDialogButton"
                Layout.alignment: Qt.AlignTop
                visible: dialog.welcome
                glyph: "close"
                text: qsTr("Закрыть")
                reduceMotion: dialog.reduceMotion
                onClicked: dialog.close()
            }
        }

        Copy {
            text: dialog.title
            color: dialog.foreground
            font.pixelSize: 23
            font.weight: Font.Bold
        }

        Copy {
            text: dialog.welcome
                ? qsTr("Собери друзей в одном месте. Тут можно болтать, заходить в голосовые комнаты и собираться на следующую игру.")
                : dialog.joining ? qsTr("Введи код, который тебе прислали, чтобы попасть на сервер друзей.")
                : qsTr("Выбери название, по которому друзья узнают ваш сервер.")
        }

        ColumnLayout {
            Layout.fillWidth: true
            visible: dialog.welcome
            spacing: 12

            DialogButton {
                id: openCreate
                objectName: "newCommunityButton"
                Layout.fillWidth: true
                Layout.topMargin: 3
                primary: true
                glyph: "add"
                text: qsTr("Создать")
                onClicked: dialog.navigate(ServerDialog.Create)
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                Layout.topMargin: 3
                color: dialog.outline
            }

            Copy {
                horizontalAlignment: Text.AlignHCenter
                text: qsTr("У вас уже есть приглашение?")
                color: dialog.foreground
                font.weight: Font.DemiBold
            }

            DialogButton {
                id: openJoin
                objectName: "acceptInviteButton"
                Layout.fillWidth: true
                glyph: "link"
                text: qsTr("Присоединиться к серверу")
                onClicked: dialog.navigate(ServerDialog.Join)
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            visible: !dialog.welcome
            spacing: 7

            Copy {
                Layout.topMargin: 3
                text: dialog.joining ? qsTr("Код приглашения") : qsTr("Название сервера")
                color: dialog.foreground
                font.weight: Font.DemiBold
            }

            FormField {
                id: nameInput
                objectName: "serverNameInput"
                visible: !dialog.joining
                maximumLength: 80
                placeholderText: qsTr("Например, Вечерняя команда")
                Accessible.name: qsTr("Название сервера")
            }

            FormField {
                id: inviteInput
                objectName: "serverInviteInput"
                visible: dialog.joining
                maximumLength: 160
                placeholderText: qsTr("Вставь код приглашения")
                Accessible.name: qsTr("Код приглашения")
            }

            Copy {
                visible: dialog.joining
                text: qsTr("Пример кода: %1").arg("K7MQ4LAVD2XJ6T3PR5YWQFNCZE")
                font.pixelSize: 12
            }

            Copy {
                objectName: "serverActionError"
                visible: text.length > 0
                text: dialog.communities.actionError
                color: Theme.danger
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 10
                spacing: 8

                DialogButton {
                    objectName: "serverDialogBackButton"
                    enabled: !dialog.busy
                    glyph: "back"
                    text: qsTr("Назад")
                    onClicked: dialog.navigate(ServerDialog.Welcome)
                }

                Item { Layout.fillWidth: true }

                DialogButton {
                    id: confirm
                    objectName: "serverDialogConfirmButton"
                    enabled: !dialog.busy && (dialog.joining ? inviteInput.text : nameInput.text).trim().length > 0
                    primary: true
                    working: dialog.busy
                    glyph: dialog.joining ? "link" : "add"
                    text: dialog.joining ? (working ? qsTr("Присоединяемся…") : qsTr("Присоединиться"))
                        : working ? qsTr("Создаём…") : qsTr("Создать")
                    onClicked: dialog.submit()
                }
            }
        }
    }
}
