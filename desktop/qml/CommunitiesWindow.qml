pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import QtQuick.Controls.Basic as Basic

Window {
    id: root
    objectName: "communitiesWindow"

    required property var communities
    required property var chat
    required property var openProfile
    required property var openVoiceTest
    property bool compactChannelOpen: false
    property bool reduceMotion: false

    readonly property color foreground: "#edf5fb"
    readonly property color secondary: "#a9bed1"
    readonly property color accent: "#6ab4f4"
    readonly property color outline: "#2b3c4c"
    readonly property color danger: "#ff9ba9"
    readonly property color surface: "#1d2b39"
    readonly property color railSurface: "#101922"
    readonly property color navigationSurface: "#17212b"
    readonly property color conversationSurface: "#131e29"
    readonly property color selectedSurface: "#263d53"
    readonly property color outgoingSurface: "#24445e"
    readonly property bool compact: width < 750
    readonly property bool textChannel: communities.channelType === "text"
    readonly property bool voiceChannel: communities.channelType === "voice"

    title: "Voysik"
    width: 1120
    height: 720
    minimumWidth: 460
    minimumHeight: 535
    color: conversationSurface

    function openChannel(channelId) {
        const openingPane = compact && !compactChannelOpen
        const changingChannel = communities.channelId !== channelId
        communities.selectChannel(channelId)
        compactChannelOpen = true
        if (compact)
            backToChannels.forceActiveFocus()
        if (!reduceMotion && (openingPane || changingChannel))
            paneReveal.restart()
    }

    function closeChannelPane() {
        compactChannelOpen = false
        if (channelList.currentItem)
            channelList.currentItem.forceActiveFocus()
        else
            channelList.forceActiveFocus()
    }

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
        if (visible) {
            if (compact && compactChannelOpen)
                backToChannels.forceActiveFocus()
            else
                newCommunity.forceActiveFocus()
        } else {
            editor.close()
            compactChannelOpen = false
        }
    }

    onReduceMotionChanged: {
        if (reduceMotion) {
            paneReveal.stop()
            paneBody.opacity = 1
        }
    }

    Connections {
        target: root.communities
        function onChannelChanged() {
            if (!root.communities.channelId.length)
                root.compactChannelOpen = false
        }
    }

    component ActionIcon: IconButton {
        reduceMotion: root.reduceMotion
        accent: root.accent
        ink: root.secondary
    }

    component AppButton: Basic.Button {
        id: button

        property bool primary: false
        implicitHeight: 36
        horizontalPadding: 13
        hoverEnabled: true
        font.pixelSize: 13
        font.weight: Font.DemiBold

        contentItem: Text {
            text: button.text
            textFormat: Text.PlainText
            font: button.font
            color: !button.enabled ? root.secondary : button.primary ? "#102437" : root.foreground
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: 8
            color: button.primary && button.enabled ? (button.down ? "#4c98d9" : button.hovered ? "#8fcbfc" : root.accent)
                : button.down ? "#344d63" : button.hovered ? root.selectedSurface : root.surface
            border.width: button.visualFocus ? 2 : 1
            border.color: button.visualFocus ? root.accent : button.primary && button.enabled ? "transparent" : root.outline
            Behavior on color {
                enabled: !root.reduceMotion
                ColorAnimation { duration: 130 }
            }
        }
    }

    component BodyLabel: Text {
        color: root.secondary
        font.pixelSize: 13
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
    }

    component PaneTitle: Text {
        color: root.foreground
        font.pixelSize: 15
        font.weight: Font.DemiBold
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        Rectangle {
            id: rail
            Layout.preferredWidth: 65
            Layout.fillHeight: true
            color: root.railSurface

            ColumnLayout {
                anchors.fill: parent
                anchors.topMargin: 13
                anchors.bottomMargin: 13
                spacing: 7

                VoiceMark {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 34
                    Accessible.role: Accessible.Graphic
                    Accessible.name: "Voysik"
                }
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 25
                    Layout.preferredHeight: 1
                    Layout.topMargin: 5
                    Layout.bottomMargin: 4
                    color: root.outline
                }
                ListView {
                    id: communityList
                    objectName: "communityList"
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(contentHeight, Math.max(0, rail.height - 246))
                    visible: count > 0
                    clip: true
                    spacing: 4
                    reuseItems: true
                    model: root.communities.communities
                    Accessible.role: Accessible.List
                    Accessible.name: qsTr("Сообщества")

                    delegate: Basic.ItemDelegate {
                        id: communityTile

                        required property string itemId
                        required property string itemName
                        required property string itemKind
                        readonly property string roleName: itemKind === "owner" ? qsTr("Владелец")
                            : itemKind === "admin" ? qsTr("Администратор") : qsTr("Участник")

                        width: communityList.width
                        height: 42
                        padding: 0
                        hoverEnabled: true
                        text: itemName
                        highlighted: root.communities.communityId === itemId
                        Accessible.name: qsTr("%1, %2").arg(itemName).arg(roleName)
                        Controls.ToolTip.text: itemName
                        Controls.ToolTip.visible: hovered
                        Controls.ToolTip.delay: 450

                        onClicked: {
                            root.communities.selectCommunity(itemId)
                            if (root.compact)
                                root.closeChannelPane()
                        }

                        background: Item {
                            Rectangle {
                                width: 3
                                height: communityTile.highlighted ? 22 : communityTile.hovered ? 10 : 0
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                radius: 2
                                color: root.accent
                                Behavior on height {
                                    enabled: !root.reduceMotion
                                    NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                                }
                            }
                            Rectangle {
                                width: 38
                                height: 38
                                anchors.centerIn: parent
                                radius: communityTile.highlighted ? 11 : 13
                                color: communityTile.highlighted ? root.selectedSurface
                                    : communityTile.hovered ? "#223448" : root.navigationSurface
                                border.width: communityTile.visualFocus ? 2 : 1
                                border.color: communityTile.visualFocus ? root.accent
                                    : communityTile.highlighted ? "#426484" : root.outline
                                Behavior on color {
                                    enabled: !root.reduceMotion
                                    ColorAnimation { duration: 130 }
                                }
                            }
                        }
                        contentItem: Text {
                            text: communityTile.itemName.trim().split(/\s+/, 2)
                                .map(word => Array.from(word)[0] || "").join("").toLocaleUpperCase()
                            color: communityTile.highlighted ? root.accent : root.foreground
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                }
                ActionIcon {
                    id: newCommunity
                    objectName: "newCommunityButton"
                    Layout.alignment: Qt.AlignHCenter
                    glyph: "add"
                    ink: root.accent
                    text: qsTr("Создать сообщество")
                    enabled: !root.communities.actionBusy
                    onClicked: root.openAction("community")
                }
                ActionIcon {
                    objectName: "acceptInviteButton"
                    Layout.alignment: Qt.AlignHCenter
                    glyph: "link"
                    text: qsTr("Ввести приглашение")
                    enabled: !root.communities.actionBusy
                    onClicked: root.openAction("accept")
                }
                Item { Layout.fillHeight: true }
                ActionIcon {
                    id: settingsButton
                    objectName: "motionSettingsButton"
                    Layout.alignment: Qt.AlignHCenter
                    glyph: "settings"
                    text: qsTr("Настройки")
                    onClicked: settingsMenu.popup(settingsButton, width + 10, -settingsMenu.implicitHeight + height)
                }
                ActionIcon {
                    objectName: "profileButton"
                    Layout.alignment: Qt.AlignHCenter
                    glyph: "profile"
                    text: qsTr("Мой профиль")
                    ink: root.accent
                    onClicked: root.openProfile.trigger()
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                Rectangle {
                    Layout.preferredWidth: 250
                    Layout.fillWidth: root.compact
                    Layout.fillHeight: true
                    visible: !root.compact || !root.compactChannelOpen
                    color: root.navigationSurface

                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 0

                        PaneTitle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 54
                            Layout.leftMargin: 16
                            Layout.rightMargin: 12
                            verticalAlignment: Text.AlignVCenter
                            text: root.communities.communityName || qsTr("Сообщества")
                        }
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: root.outline
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 45
                            Layout.leftMargin: 16
                            Layout.rightMargin: 9
                            visible: root.communities.communityId.length > 0
                            spacing: 0

                            Text {
                                Layout.fillWidth: true
                                text: qsTr("Каналы")
                                color: root.secondary
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                            }
                            ActionIcon {
                                objectName: "shareInviteButton"
                                visible: root.communities.canManage
                                enabled: !root.communities.actionBusy
                                glyph: "invite"
                                text: qsTr("Пригласить игрока")
                                onClicked: root.openAction("invite")
                            }
                            ActionIcon {
                                objectName: "newChannelButton"
                                visible: root.communities.canManage
                                enabled: !root.communities.actionBusy
                                glyph: "add"
                                text: qsTr("Создать канал")
                                onClicked: root.openAction("channel")
                            }
                        }
                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.leftMargin: 8
                            Layout.rightMargin: 8
                            Layout.bottomMargin: 8

                            ListView {
                                id: channelList
                                objectName: "channelList"
                                anchors.fill: parent
                                clip: true
                                spacing: 3
                                reuseItems: true
                                model: root.communities.channels
                                Accessible.role: Accessible.List
                                Accessible.name: qsTr("Каналы")
                                Basic.ScrollBar.vertical: Basic.ScrollBar {}

                                delegate: Basic.ItemDelegate {
                                    id: channelTile

                                    required property string itemId
                                    required property string itemName
                                    required property string itemKind

                                    width: channelList.width
                                    height: 36
                                    horizontalPadding: 9
                                    text: itemName
                                    highlighted: root.communities.channelId === itemId
                                    hoverEnabled: true
                                    Accessible.name: itemKind === "voice" ? qsTr("Голосовой канал %1").arg(itemName)
                                        : qsTr("Текстовый канал %1").arg(itemName)
                                    onClicked: root.openChannel(itemId)

                                    background: Rectangle {
                                        radius: 8
                                        color: channelTile.highlighted ? root.selectedSurface
                                            : channelTile.hovered ? root.surface : "transparent"
                                        border.width: channelTile.visualFocus ? 2 : 0
                                        border.color: root.accent
                                        Behavior on color {
                                            enabled: !root.reduceMotion
                                            ColorAnimation { duration: 130 }
                                        }
                                    }
                                    contentItem: RowLayout {
                                        spacing: 9
                                        IconGlyph {
                                            Layout.preferredWidth: 17
                                            Layout.preferredHeight: 17
                                            name: channelTile.itemKind
                                            ink: channelTile.highlighted ? root.accent : root.secondary
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: channelTile.itemName
                                            textFormat: Text.PlainText
                                            elide: Text.ElideRight
                                            color: channelTile.highlighted || channelTile.hovered ? root.foreground : root.secondary
                                            font.pixelSize: 13
                                        }
                                    }
                                }
                            }
                            BodyLabel {
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.margins: 9
                                visible: channelList.count === 0 && (root.compact || root.communities.communityId.length > 0)
                                text: root.communities.communitiesLoading ? qsTr("Загружаем сообщества…")
                                    : !root.communities.communityId.length ? qsTr("Создайте сообщество или введите приглашение.")
                                    : root.communities.channelsLoading ? qsTr("Загружаем каналы…") : qsTr("Каналов пока нет.")
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1
                    visible: !root.compact
                    color: root.outline
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: !root.compact || root.compactChannelOpen
                    spacing: 0

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 54
                        visible: root.communities.channelId.length > 0
                        color: root.conversationSurface

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: root.compact ? 9 : 19
                            anchors.rightMargin: root.compact ? 9 : 14
                            spacing: 9

                            ActionIcon {
                                id: backToChannels
                                objectName: "backToChannelsButton"
                                visible: root.compact
                                glyph: "back"
                                text: qsTr("К списку каналов")
                                onClicked: root.closeChannelPane()
                            }
                            IconGlyph {
                                Layout.preferredWidth: 19
                                Layout.preferredHeight: 19
                                name: root.communities.channelType
                                ink: root.accent
                            }
                            PaneTitle {
                                Layout.fillWidth: true
                                text: root.communities.channelName
                            }
                            ActionIcon {
                                objectName: "loadOlderMessagesButton"
                                visible: root.textChannel && (root.chat.hasOlder || root.chat.loadingOlder)
                                enabled: !root.chat.loadingOlder && !root.chat.loading
                                glyph: root.chat.loadingOlder ? "reload" : "history"
                                busy: root.chat.loadingOlder
                                text: qsTr("Загрузить предыдущие сообщения")
                                onClicked: root.chat.loadOlder()
                            }
                            ActionIcon {
                                objectName: "reloadMessagesButton"
                                visible: root.textChannel
                                enabled: !root.chat.loading && !root.chat.loadingOlder
                                glyph: "reload"
                                busy: root.chat.loading
                                text: qsTr("Обновить сообщения")
                                onClicked: root.chat.reload()
                            }
                        }
                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: 1
                            color: root.outline
                        }
                    }
                    Item {
                        id: paneBody
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        OpacityAnimator {
                            id: paneReveal
                            target: paneBody
                            from: 0.6
                            to: 1
                            duration: 160
                            easing.type: Easing.OutCubic
                        }
                        ColumnLayout {
                            anchors.fill: parent
                            visible: root.textChannel
                            spacing: 0

                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                ListView {
                                    id: messageList
                                    objectName: "messageList"
                                    property bool followTail: true
                                    readonly property real firstContentY: originY - topMargin
                                    readonly property real lastContentY: Math.max(firstContentY,
                                        originY + contentHeight + bottomMargin - height)
                                    anchors.fill: parent
                                    topMargin: Math.max(18, height - contentHeight - bottomMargin)
                                    bottomMargin: 10
                                    clip: true
                                    spacing: 9
                                    reuseItems: true
                                    activeFocusOnTab: true
                                    Accessible.role: Accessible.List
                                    Accessible.name: qsTr("История сообщений")
                                    model: root.chat.messages
                                    Basic.ScrollBar.vertical: Basic.ScrollBar { id: historyScrollBar }

                                    function positionAtTail() {
                                        if (visible && followTail && count > 0) {
                                            positionViewAtEnd()
                                            // Qt positions the last delegate above the viewport edge without its margin.
                                            contentY = lastContentY
                                        }
                                    }

                                    function scrollPage(direction) {
                                        contentY = Math.max(firstContentY,
                                            Math.min(lastContentY, contentY + direction * height * 0.9))
                                        followTail = contentY >= lastContentY
                                    }

                                    Keys.onPressed: event => {
                                        switch (event.key) {
                                        case Qt.Key_PageUp:
                                            scrollPage(-1)
                                            break
                                        case Qt.Key_PageDown:
                                            scrollPage(1)
                                            break
                                        case Qt.Key_Home:
                                            positionViewAtBeginning()
                                            contentY = firstContentY
                                            followTail = contentY >= lastContentY
                                            break
                                        case Qt.Key_End:
                                            followTail = true
                                            positionAtTail()
                                            break
                                        default: return
                                        }
                                        event.accepted = true
                                    }

                                    onAtYEndChanged: {
                                        if (moving || historyScrollBar.pressed)
                                            followTail = atYEnd
                                    }
                                    onCountChanged: {
                                        if (followTail && !root.chat.loadingOlder)
                                            Qt.callLater(positionAtTail)
                                    }
                                    onVisibleChanged: Qt.callLater(positionAtTail)
                                    onWidthChanged: Qt.callLater(positionAtTail)
                                    onHeightChanged: Qt.callLater(positionAtTail)
                                    Connections {
                                        target: root.chat
                                        function onChannelIdChanged() {
                                            messageList.followTail = true
                                            Qt.callLater(messageList.positionAtTail)
                                        }
                                    }

                                    delegate: Item {
                                        id: message
                                        required property string authorName
                                        required property string messageText
                                        required property string createdAt
                                        required property bool ownMessage
                                        width: messageList.width
                                        height: bubble.height
                                        Accessible.role: Accessible.StaticText
                                        Accessible.name: qsTr("%1, %2. %3")
                                            .arg(ownMessage ? qsTr("Вы") : authorName)
                                            .arg(createdAt)
                                            .arg(messageText)

                                        Rectangle {
                                            id: bubble
                                            Accessible.ignored: true
                                            x: message.ownMessage ? parent.width - width - 22 : 22
                                            width: Math.min(
                                                Math.ceil(Math.max(messageBody.implicitWidth, messageMeta.implicitWidth)) + 27,
                                                600, parent.width * 0.8)
                                            height: bubbleContents.implicitHeight + 20
                                            radius: 11
                                            color: message.ownMessage ? root.outgoingSurface : root.surface

                                            ColumnLayout {
                                                id: bubbleContents
                                                anchors.fill: parent
                                                anchors.leftMargin: 13
                                                anchors.rightMargin: 13
                                                anchors.topMargin: 10
                                                anchors.bottomMargin: 10
                                                spacing: 4
                                                RowLayout {
                                                    id: messageMeta
                                                    Layout.fillWidth: true
                                                    spacing: 8
                                                    Text {
                                                        Layout.fillWidth: true
                                                        text: message.ownMessage ? qsTr("Вы") : message.authorName
                                                        textFormat: Text.PlainText
                                                        elide: Text.ElideRight
                                                        color: root.accent
                                                        font.pixelSize: 12
                                                        font.weight: Font.DemiBold
                                                    }
                                                    Text {
                                                        text: message.createdAt
                                                        textFormat: Text.PlainText
                                                        color: root.secondary
                                                        font.pixelSize: 11
                                                    }
                                                }
                                                Text {
                                                    id: messageBody
                                                    Layout.fillWidth: true
                                                    text: message.messageText
                                                    textFormat: Text.PlainText
                                                    wrapMode: Text.Wrap
                                                    color: root.foreground
                                                    font.pixelSize: 14
                                                }
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: 1
                                    color: "transparent"
                                    border.color: "#426484"
                                    border.width: 1
                                    visible: messageList.activeFocus
                                }

                                BodyLabel {
                                    anchors.centerIn: parent
                                    width: Math.min(300, parent.width - 40)
                                    horizontalAlignment: Text.AlignHCenter
                                    visible: messageList.count === 0
                                    text: root.chat.loading ? qsTr("Загружаем сообщения…")
                                        : root.chat.historyError || qsTr("Сообщений пока нет")
                                    color: root.chat.historyError.length ? root.danger : root.secondary
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: composerLayout.implicitHeight + 20
                                color: root.conversationSurface
                                ColumnLayout {
                                    id: composerLayout
                                    anchors.fill: parent
                                    anchors.leftMargin: 16
                                    anchors.rightMargin: 16
                                    anchors.topMargin: 10
                                    anchors.bottomMargin: 10
                                    spacing: 7
                                    BodyLabel {
                                        Layout.fillWidth: true
                                        visible: messageList.count > 0 && root.chat.historyError.length > 0
                                        text: root.chat.historyError
                                        color: root.danger
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true
                                        visible: root.chat.sendError.length > 0
                                        BodyLabel {
                                            Layout.fillWidth: true
                                            text: root.chat.sendError
                                            color: root.danger
                                        }
                                        ActionIcon {
                                            objectName: "retrySendMessageButton"
                                            visible: root.chat.sendFailed
                                            enabled: !root.chat.sending
                                            glyph: "reload"
                                            text: qsTr("Повторить отправку")
                                            onClicked: root.chat.retrySend()
                                        }
                                    }
                                    BodyLabel {
                                        Layout.fillWidth: true
                                        visible: composer.overLimit
                                        color: root.danger
                                        text: qsTr("Длина сообщения не должна превышать 2000 символов.")
                                    }
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: composerRow.implicitHeight + 8
                                        radius: 11
                                        color: root.surface
                                        border.color: composer.activeFocus ? root.accent : root.outline

                                        RowLayout {
                                            id: composerRow
                                            anchors.fill: parent
                                            anchors.margins: 4
                                            spacing: 4

                                            Basic.ScrollView {
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: Math.min(100, Math.max(36, composer.implicitHeight))
                                                contentWidth: availableWidth
                                                Basic.ScrollBar.horizontal.policy: Controls.ScrollBar.AlwaysOff
                                                Basic.TextArea {
                                                    id: composer
                                                    objectName: "messageComposer"
                                                    // The server counts Unicode code points, so each UTF-16 pair counts once.
                                                    readonly property bool overLimit: text.length > 2000
                                                        && text.replace(/[\uD800-\uDBFF][\uDC00-\uDFFF]/g, " ").length > 2000
                                                    text: root.chat.draft
                                                    placeholderText: qsTr("Написать сообщение…")
                                                    Accessible.name: qsTr("Сообщение для канала")
                                                    color: root.foreground
                                                    placeholderTextColor: root.secondary
                                                    wrapMode: TextEdit.Wrap
                                                    selectByMouse: true
                                                    font.pixelSize: 14
                                                    leftPadding: 10
                                                    rightPadding: 10
                                                    topPadding: 9
                                                    bottomPadding: 9
                                                    background: null
                                                    onTextChanged: {
                                                        if (root.chat.draft !== text)
                                                            root.chat.draft = text
                                                    }
                                                    Keys.onPressed: event => {
                                                        if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                                                            && !(event.modifiers & Qt.ShiftModifier) && !inputMethodComposing) {
                                                            event.accepted = true
                                                            if (sendButton.enabled)
                                                                root.chat.send()
                                                        }
                                                    }
                                                }
                                            }
                                            ActionIcon {
                                                id: sendButton
                                                objectName: "sendMessageButton"
                                                Layout.alignment: Qt.AlignBottom
                                                Layout.bottomMargin: 1
                                                glyph: root.chat.sending ? "reload" : "send"
                                                busy: root.chat.sending
                                                filled: true
                                                enabled: root.chat.channelId.length > 0 && !root.chat.sending
                                                    && !composer.overLimit && composer.text.trim().length > 0
                                                text: root.chat.sending ? qsTr("Отправляем…") : qsTr("Отправить сообщение")
                                                onClicked: root.chat.send()
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        ColumnLayout {
                            anchors.centerIn: parent
                            width: Math.min(310, parent.width - 36)
                            visible: !root.textChannel
                            spacing: 12

                            VoiceMark {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: 52
                                Layout.preferredHeight: 52
                                face: root.selectedSurface
                                ink: root.accent
                            }
                            BodyLabel {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                visible: !root.voiceChannel
                                text: root.communities.communitiesLoading ? qsTr("Загружаем сообщества…")
                                    : root.communities.communityId.length ? qsTr("Выберите канал")
                                    : qsTr("Создайте сообщество или введите приглашение")
                            }
                            AppButton {
                                objectName: "joinVoiceButton"
                                Layout.alignment: Qt.AlignHCenter
                                visible: root.voiceChannel && !root.communities.voiceActive
                                primary: true
                                text: qsTr("Войти в голос")
                                onClicked: root.communities.joinVoice()
                            }
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: voiceDock.implicitHeight + 12
                visible: root.communities.voiceActive || root.communities.voiceStatus.length > 0
                    || root.communities.audioError.length > 0 || root.communities.status.length > 0
                color: root.navigationSurface

                Rectangle {
                    width: parent.width
                    height: 1
                    color: root.outline
                }
                ColumnLayout {
                    id: voiceDock
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 12
                    anchors.topMargin: 6
                    anchors.bottomMargin: 6
                    spacing: 4

                    RowLayout {
                        Layout.fillWidth: true
                        visible: root.communities.voiceActive || root.communities.voiceStatus.length > 0
                        spacing: 9

                        IconGlyph {
                            Layout.preferredWidth: 18
                            Layout.preferredHeight: 18
                            name: "voice"
                            ink: root.communities.voiceActive ? root.accent : root.danger
                        }
                        BodyLabel {
                            objectName: "voiceStatusLabel"
                            Layout.fillWidth: true
                            text: root.communities.voiceStatus
                            color: root.communities.voiceActive ? root.foreground : root.danger
                        }
                        ActionIcon {
                            objectName: "voiceMicrophoneButton"
                            visible: root.communities.voiceActive
                            enabled: root.communities.canToggleMicrophone
                            glyph: root.communities.microphoneEnabled ? "microphone" : "muted"
                            ink: root.communities.microphoneEnabled ? root.accent : root.secondary
                            text: root.communities.microphoneEnabled ? qsTr("Выключить микрофон")
                                : qsTr("Включить микрофон")
                            onClicked: root.communities.toggleMicrophone()
                        }
                        ActionIcon {
                            objectName: "leaveVoiceButton"
                            visible: root.communities.voiceActive
                            glyph: "leave"
                            ink: root.danger
                            text: qsTr("Выйти из голосового канала")
                            onClicked: root.communities.leaveVoice()
                        }
                    }
                    BodyLabel {
                        Layout.fillWidth: true
                        visible: text.length > 0
                        text: root.communities.audioError || root.communities.status
                        color: root.danger
                    }
                }
            }
        }
    }

    component SettingsItem: Basic.MenuItem {
        id: item
        implicitHeight: 35
        leftPadding: 12
        rightPadding: 12

        contentItem: Text {
            text: item.checkable && item.checked ? "✓  " + item.text : item.text
            color: root.foreground
            verticalAlignment: Text.AlignVCenter
            font.pixelSize: 13
        }
        background: Rectangle {
            radius: 6
            color: item.highlighted ? root.selectedSurface : "transparent"
        }
    }

    Basic.Menu {
        id: settingsMenu
        popupType: Controls.Popup.Item
        width: 248
        padding: 5

        background: Rectangle {
            radius: 10
            color: root.surface
            border.color: root.outline
        }

        SettingsItem {
            objectName: "voiceTestButton"
            text: qsTr("Тест голоса")
            onTriggered: root.openVoiceTest.trigger()
        }
        SettingsItem {
            objectName: "reloadCommunitiesButton"
            enabled: !root.communities.communitiesLoading && !root.communities.actionBusy
            text: qsTr("Обновить сообщества и каналы")
            onTriggered: root.communities.reload()
        }
        SettingsItem {
            objectName: "reduceMotionMenuItem"
            text: qsTr("Уменьшить движение")
            checkable: true
            checked: root.reduceMotion
            onToggled: root.reduceMotion = checked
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
        width: Math.min(390, parent.width - 32)
        padding: 18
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
            color: root.surface
            border.color: root.outline
        }

        contentItem: ColumnLayout {
            spacing: 13
            Text {
                Layout.fillWidth: true
                text: editor.action === "community" ? qsTr("Создать сообщество")
                    : editor.action === "channel" ? qsTr("Создать канал")
                    : editor.action === "accept" ? qsTr("Ввести приглашение") : qsTr("Пригласить игрока")
                color: root.foreground
                font.pixelSize: 18
                font.weight: Font.DemiBold
            }
            BodyLabel {
                Layout.fillWidth: true
                visible: editor.action === "invite" && !editor.code.length
                text: qsTr("Код действует 7 дней и позволяет присоединиться одному игроку.")
            }
            Basic.TextField {
                id: entry
                objectName: "communityActionInput"
                Layout.fillWidth: true
                Layout.preferredHeight: 38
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
                    radius: 8
                    color: root.navigationSurface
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
            BodyLabel {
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
