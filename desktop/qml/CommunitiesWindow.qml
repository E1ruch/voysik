pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import QtQuick.Controls.Basic as Basic

Window {
    id: root
    objectName: "communitiesWindow"
    required property var communities
    required property var openProfile
    required property var openVoiceTest
    title: "Voysik"
    width: 1060
    height: 680
    minimumWidth: 790
    minimumHeight: 535
    color: "#17212b"

    readonly property color foreground: "#f3f8fc"
    readonly property color secondary: "#a9bed1"
    readonly property color accent: "#6ab4f4"
    readonly property color outline: "#314458"
    readonly property color danger: "#ffbac6"

    function openAction(action) {
        editor.action = action
        editor.code = ""
        editor.copied = false
        editor.type = "text"
        entry.clear()
        communities.clearActionError()
        editor.open()
    }

    onVisibleChanged: {
        if (visible)
            newCommunity.forceActiveFocus()
        else
            editor.close()
    }

    component AppButton: Basic.Button {
        id: button
        property bool primary: false
        implicitHeight: 38
        leftPadding: 13
        rightPadding: 13
        hoverEnabled: true
        font.pixelSize: 13
        font.weight: Font.DemiBold
        contentItem: Text {
            text: button.text
            textFormat: Text.PlainText
            font: button.font
            color: !button.enabled ? "#8297aa" : button.primary ? "#10273b" : root.foreground
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: 7
            color: button.primary ? (!button.enabled ? "#2a4055" : button.down ? "#59a0da"
                : button.hovered ? "#8bc9fc" : root.accent)
                : button.down ? "#2c4258" : button.hovered ? "#25384b" : "transparent"
            border.width: button.visualFocus ? 2 : 1
            border.color: button.visualFocus ? "#d7ecff" : button.primary ? "transparent" : root.outline
        }
    }

    component ListEntry: Basic.ItemDelegate {
        id: tile
        property string symbol
        property string subtitle
        property bool voice: false
        horizontalPadding: 10
        hoverEnabled: true
        implicitHeight: subtitle.length ? 55 : 45
        Accessible.name: subtitle.length ? qsTr("%1, %2").arg(text).arg(subtitle) : text
        background: Rectangle {
            radius: 8
            color: tile.highlighted ? "#29445d" : tile.hovered ? "#233548" : "transparent"
            border.width: tile.visualFocus ? 2 : 0
            border.color: root.accent
        }
        contentItem: RowLayout {
            spacing: 10
            Rectangle {
                Layout.preferredWidth: 30
                Layout.preferredHeight: 30
                radius: 7
                color: tile.highlighted ? "#375d7f" : "#26394c"
                Text {
                    visible: !tile.voice
                    anchors.centerIn: parent
                    text: tile.symbol
                    textFormat: Text.PlainText
                    color: tile.highlighted ? "#d4ebff" : root.secondary
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                }
                VoiceMark {
                    visible: tile.voice
                    anchors.centerIn: parent
                    width: 18
                    height: 18
                    face: "#b2d8fa"
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Text {
                    Layout.fillWidth: true
                    text: tile.text
                    textFormat: Text.PlainText
                    color: root.foreground
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Text {
                    Layout.fillWidth: true
                    visible: text.length > 0
                    text: tile.subtitle
                    color: root.secondary
                    font.pixelSize: 11
                    elide: Text.ElideRight
                }
            }
        }
    }

    component EmptyLabel: Text {
        color: root.secondary
        font.pixelSize: 13
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 66
            color: "#17212b"
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 20
                anchors.rightMargin: 20
                spacing: 10
                VoiceMark { Layout.preferredWidth: 30; Layout.preferredHeight: 30 }
                Text {
                    text: "Voysik"
                    font.pixelSize: 21
                    font.weight: Font.Bold
                    color: root.foreground
                }
                Item { Layout.fillWidth: true }
                AppButton {
                    objectName: "voiceTestButton"
                    text: qsTr("Тест голоса")
                    onClicked: root.openVoiceTest.trigger()
                }
                AppButton {
                    objectName: "profileButton"
                    text: qsTr("Мой профиль")
                    onClicked: root.openProfile.trigger()
                }
            }
        }

        Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: root.outline }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            Rectangle {
                Layout.preferredWidth: 224
                Layout.fillHeight: true
                color: "#192735"
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 10
                    Text {
                        Layout.leftMargin: 5
                        Layout.topMargin: 7
                        Layout.bottomMargin: 4
                        text: qsTr("Сообщества")
                        color: root.foreground
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                    }
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        ListView {
                            id: communityList
                            objectName: "communityList"
                            anchors.fill: parent
                            clip: true
                            spacing: 3
                            model: root.communities.communities
                            Basic.ScrollBar.vertical: Basic.ScrollBar {}
                            delegate: ListEntry {
                                required property string itemId
                                required property string itemName
                                required property string itemKind
                                width: communityList.width
                                text: itemName
                                symbol: itemName.charAt(0).toUpperCase()
                                subtitle: itemKind === "owner" ? qsTr("Владелец")
                                    : itemKind === "admin" ? qsTr("Администратор") : qsTr("Участник")
                                highlighted: root.communities.communityId === itemId
                                onClicked: root.communities.selectCommunity(itemId)
                            }
                        }
                        EmptyLabel {
                            anchors.fill: parent
                            anchors.margins: 5
                            visible: communityList.count === 0 && root.communities.status.length === 0
                            text: root.communities.communitiesLoading ? qsTr("Загружаем сообщества…")
                                : qsTr("У вас пока нет сообществ.")
                        }
                    }
                    AppButton {
                        id: newCommunity
                        objectName: "newCommunityButton"
                        Layout.fillWidth: true
                        primary: true
                        text: qsTr("Создать сообщество")
                        enabled: !root.communities.communitiesLoading && !root.communities.actionBusy
                        onClicked: root.openAction("community")
                    }
                    AppButton {
                        objectName: "acceptInviteButton"
                        Layout.fillWidth: true
                        text: qsTr("Ввести приглашение")
                        enabled: !root.communities.communitiesLoading && !root.communities.actionBusy
                        onClicked: root.openAction("accept")
                    }
                }
            }

            Rectangle { Layout.fillHeight: true; Layout.preferredWidth: 1; color: root.outline }

            Rectangle {
                Layout.preferredWidth: 229
                Layout.fillHeight: true
                color: "#1d2c3b"
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 10
                    Text {
                        Layout.fillWidth: true
                        Layout.leftMargin: 5
                        Layout.topMargin: 7
                        Layout.bottomMargin: 4
                        text: root.communities.communityName || qsTr("Каналы")
                        textFormat: Text.PlainText
                        color: root.foreground
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        ListView {
                            id: channelList
                            objectName: "channelList"
                            anchors.fill: parent
                            clip: true
                            spacing: 3
                            model: root.communities.channels
                            Basic.ScrollBar.vertical: Basic.ScrollBar {}
                            delegate: ListEntry {
                                required property string itemId
                                required property string itemName
                                required property string itemKind
                                width: channelList.width
                                text: itemName
                                symbol: "#"
                                voice: itemKind === "voice"
                                subtitle: itemKind === "voice" ? qsTr("Голосовой") : qsTr("Текстовый")
                                highlighted: root.communities.channelId === itemId
                                onClicked: root.communities.selectChannel(itemId)
                            }
                        }
                        EmptyLabel {
                            anchors.fill: parent
                            anchors.margins: 5
                            visible: root.communities.communityId.length > 0 && channelList.count === 0
                                && root.communities.status.length === 0
                            text: root.communities.channelsLoading ? qsTr("Загружаем каналы…") : qsTr("Каналов пока нет.")
                        }
                    }
                    AppButton {
                        objectName: "newChannelButton"
                        Layout.fillWidth: true
                        visible: root.communities.canManage
                        enabled: !root.communities.channelsLoading && !root.communities.actionBusy
                        text: qsTr("Создать канал")
                        onClicked: root.openAction("channel")
                    }
                    AppButton {
                        objectName: "shareInviteButton"
                        Layout.fillWidth: true
                        visible: root.communities.canManage
                        enabled: !root.communities.actionBusy
                        text: qsTr("Пригласить игрока")
                        onClicked: root.openAction("invite")
                    }
                    AppButton {
                        objectName: "reloadCommunitiesButton"
                        Layout.fillWidth: true
                        enabled: !root.communities.communitiesLoading && !root.communities.actionBusy
                        text: qsTr("Обновить списки")
                        onClicked: root.communities.reload()
                    }
                }
            }

            Rectangle { Layout.fillHeight: true; Layout.preferredWidth: 1; color: root.outline }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                color: "#17212b"
                ColumnLayout {
                    anchors.fill: parent
                    spacing: 0
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        ColumnLayout {
                            anchors.centerIn: parent
                            width: Math.min(440, parent.width - 44)
                            spacing: 13
                            Rectangle {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: 67
                                Layout.preferredHeight: 67
                                radius: 16
                                color: "#223c54"
                                VoiceMark {
                                    visible: root.communities.channelType !== "text"
                                    anchors.centerIn: parent
                                    width: 37
                                    height: 37
                                    face: root.accent
                                }
                                Text {
                                    visible: root.communities.channelType === "text"
                                    anchors.centerIn: parent
                                    text: "#"
                                    color: root.accent
                                    font.pixelSize: 34
                                }
                            }
                            Text {
                                Layout.fillWidth: true
                                text: root.communities.channelName || (root.communities.communityId.length
                                    ? qsTr("Каналы сообщества") : "")
                                visible: text.length > 0
                                textFormat: Text.PlainText
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.Wrap
                                color: root.foreground
                                font.pixelSize: 24
                                font.weight: Font.DemiBold
                            }
                            EmptyLabel {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: root.communities.channelType === "voice" ? qsTr("Голосовой канал")
                                    : root.communities.channelType === "text" ? qsTr("История сообщений пока недоступна.")
                                    : root.communities.communityId.length ? qsTr("Выберите канал в списке.")
                                    : qsTr("Создайте сообщество или присоединитесь по приглашению.")
                            }
                            AppButton {
                                objectName: "joinVoiceButton"
                                Layout.alignment: Qt.AlignHCenter
                                visible: root.communities.channelType === "voice" && !root.communities.voiceActive
                                primary: true
                                text: qsTr("Войти в голос")
                                onClicked: root.communities.joinVoice()
                            }
                        }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: notices.implicitHeight + 28
                        visible: root.communities.status.length > 0 || root.communities.voiceStatus.length > 0
                        color: "#203245"
                        ColumnLayout {
                            id: notices
                            anchors.fill: parent
                            anchors.margins: 14
                            spacing: 8
                            EmptyLabel {
                                objectName: "voiceStatusLabel"
                                Layout.fillWidth: true
                                visible: text.length > 0
                                text: root.communities.voiceStatus
                                color: root.communities.voiceActive ? root.foreground : root.danger
                            }
                            EmptyLabel {
                                Layout.fillWidth: true
                                visible: text.length > 0
                                text: root.communities.audioError || root.communities.status
                                color: root.danger
                            }
                            RowLayout {
                                visible: root.communities.voiceActive
                                AppButton {
                                    objectName: "voiceMicrophoneButton"
                                    text: root.communities.microphoneEnabled ? qsTr("Выключить микрофон")
                                        : qsTr("Включить микрофон")
                                    enabled: root.communities.canToggleMicrophone
                                    onClicked: root.communities.toggleMicrophone()
                                }
                                AppButton {
                                    objectName: "leaveVoiceButton"
                                    text: qsTr("Выйти")
                                    Accessible.name: qsTr("Выйти из голосового канала")
                                    onClicked: root.communities.leaveVoice()
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Basic.Dialog {
        id: editor
        objectName: "communityActionDialog"
        property string action: "community"
        property string type: "text"
        property string code: ""
        property bool copied: false

        function submit() {
            if (!confirm.enabled)
                return
            switch (action) {
            case "community": root.communities.createCommunity(entry.text); break
            case "accept": root.communities.acceptInvite(entry.text); break
            case "channel": root.communities.createChannel(entry.text, type); break
            case "invite":
                if (code.length) {
                    root.communities.copyInvite(code)
                    copied = true
                } else {
                    root.communities.createInvite()
                }
                break
            }
        }

        parent: Controls.Overlay.overlay
        anchors.centerIn: parent
        width: 418
        padding: 21
        modal: true
        closePolicy: root.communities.actionBusy ? Controls.Popup.NoAutoClose : Controls.Popup.CloseOnEscape
        onOpened: {
            if (action === "invite")
                confirm.forceActiveFocus()
            else
                entry.forceActiveFocus()
        }
        onClosed: {
            code = ""
            entry.clear()
        }

        Connections {
            target: root.communities
            function onActionSucceeded() {
                if (editor.action !== "invite")
                    editor.close()
            }
            function onInviteCreated(code) { editor.code = code }
        }

        background: Rectangle {
            radius: 12
            color: "#1f3041"
            border.color: "#47617a"
        }

        contentItem: ColumnLayout {
            spacing: 13
            Text {
                Layout.fillWidth: true
                text: editor.action === "community" ? qsTr("Создать сообщество")
                    : editor.action === "channel" ? qsTr("Создать канал")
                    : editor.action === "accept" ? qsTr("Ввести приглашение") : qsTr("Пригласить игрока")
                color: root.foreground
                font.pixelSize: 20
                font.weight: Font.DemiBold
            }
            EmptyLabel {
                Layout.fillWidth: true
                visible: editor.action === "invite" && !editor.code.length
                text: qsTr("Код действует 7 дней и позволяет присоединиться одному игроку.")
            }
            Basic.TextField {
                id: entry
                objectName: "communityActionInput"
                Layout.fillWidth: true
                Layout.preferredHeight: 42
                visible: editor.action !== "invite" || editor.code.length > 0
                enabled: !root.communities.actionBusy
                readOnly: editor.action === "invite"
                maximumLength: editor.action === "accept" ? 160 : 80
                placeholderText: editor.action === "accept" ? qsTr("Код приглашения") : qsTr("Название")
                Accessible.name: readOnly ? qsTr("Код приглашения") : placeholderText
                selectByMouse: true
                color: root.foreground
                placeholderTextColor: root.secondary
                leftPadding: 11
                rightPadding: 11
                background: Rectangle {
                    radius: 7
                    color: "#152332"
                    border.color: entry.activeFocus ? root.accent : root.outline
                    border.width: entry.activeFocus ? 2 : 1
                }
                onAccepted: editor.submit()
                Connections {
                    target: editor
                    function onCodeChanged() {
                        if (editor.action === "invite")
                            entry.text = editor.code
                    }
                }
            }
            RowLayout {
                visible: editor.action === "channel"
                AppButton {
                    objectName: "textChannelType"
                    primary: editor.type === "text"
                    enabled: !root.communities.actionBusy
                    text: qsTr("Текстовый")
                    onClicked: editor.type = "text"
                }
                AppButton {
                    objectName: "voiceChannelType"
                    primary: editor.type === "voice"
                    enabled: !root.communities.actionBusy
                    text: qsTr("Голосовой")
                    onClicked: editor.type = "voice"
                }
            }
            EmptyLabel {
                objectName: "communityActionError"
                Layout.fillWidth: true
                visible: text.length > 0
                color: root.danger
                text: root.communities.actionError
            }
            RowLayout {
                Layout.fillWidth: true
                Item { Layout.fillWidth: true }
                AppButton {
                    objectName: "closeCommunityAction"
                    enabled: !root.communities.actionBusy
                    text: editor.code.length ? qsTr("Готово") : qsTr("Отмена")
                    onClicked: editor.close()
                }
                AppButton {
                    id: confirm
                    objectName: "confirmCommunityAction"
                    primary: true
                    enabled: !root.communities.actionBusy && (editor.action === "invite" || entry.text.trim().length > 0)
                    text: editor.action === "accept" ? qsTr("Присоединиться")
                        : editor.action !== "invite" ? qsTr("Создать")
                        : editor.copied ? qsTr("Скопировано")
                        : editor.code.length ? qsTr("Скопировать код") : qsTr("Создать код")
                    onClicked: editor.submit()
                }
            }
        }
    }
}
