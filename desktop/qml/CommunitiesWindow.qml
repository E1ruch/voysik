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
    title: "Voysik"
    width: 1060
    height: 680
    minimumWidth: 460
    minimumHeight: 535
    color: root.surface

    readonly property color foreground: "#17243b"
    readonly property color secondary: "#51617c"
    readonly property color accent: "#275cce"
    readonly property color outline: "#d8e1ef"
    readonly property color danger: "#9b293f"
    readonly property color surface: "#ffffff"
    readonly property color navigationSurface: "#f7f9fd"
    readonly property color conversationSurface: "#eef3fb"
    readonly property color selectedSurface: "#e4edff"
    readonly property bool compact: width < 800
    property bool compactChannelOpen: false
    property bool reduceMotion: false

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

    component AppButton: Basic.Button {
        id: button
        property bool primary: false
        implicitHeight: 36
        leftPadding: 13
        rightPadding: 13
        hoverEnabled: true
        font.pixelSize: 13
        font.weight: Font.DemiBold
        contentItem: Text {
            text: button.text
            textFormat: Text.PlainText
            font: button.font
            color: !button.enabled ? root.secondary : button.primary ? "#ffffff" : root.foreground
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: 11
            color: button.primary ? (!button.enabled ? "#e5eaf2" : button.down ? "#1c469f"
                : button.hovered ? "#2053bf" : root.accent)
                : button.down ? "#dbe6f8" : button.hovered ? "#edf2fb" : root.surface
            border.width: button.visualFocus ? 2 : 1
            border.color: button.visualFocus ? root.foreground : button.primary ? "transparent" : root.outline
            Behavior on color {
                enabled: !root.reduceMotion
                ColorAnimation { duration: 120 }
            }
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
        Accessible.role: Accessible.Button
        Accessible.name: subtitle.length ? qsTr("%1, %2").arg(text).arg(subtitle) : text
        Accessible.onPressAction: {
            if (tile.enabled)
                tile.clicked()
        }
        background: Rectangle {
            radius: 12
            color: tile.highlighted ? root.selectedSurface : tile.hovered ? "#edf2fa" : "transparent"
            border.width: tile.visualFocus ? 2 : 0
            border.color: root.accent
            Behavior on color {
                enabled: !root.reduceMotion
                ColorAnimation { duration: 120 }
            }
        }
        contentItem: RowLayout {
            Accessible.ignored: true
            spacing: 10
            Rectangle {
                Layout.preferredWidth: 30
                Layout.preferredHeight: 30
                radius: 10
                color: tile.highlighted ? "#d4e3ff" : "#e8eef8"
                Text {
                    visible: !tile.voice
                    anchors.centerIn: parent
                    text: tile.symbol
                    textFormat: Text.PlainText
                    color: tile.highlighted ? root.accent : root.secondary
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                }
                VoiceMark {
                    visible: tile.voice
                    anchors.centerIn: parent
                    width: 18
                    height: 18
                    ink: root.accent
                    face: "transparent"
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
            Layout.preferredHeight: 62
            color: root.surface
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                spacing: 8
                VoiceMark {
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 32
                    ink: "#ffffff"
                    face: root.accent
                }
                Text {
                    text: "Voysik"
                    font.pixelSize: 21
                    font.weight: Font.Bold
                    color: root.foreground
                }
                Item { Layout.fillWidth: true }
                AppButton {
                    id: motionButton
                    objectName: "motionSettingsButton"
                    text: root.compact ? "\u2699\uFE0E" : qsTr("Настройки")
                    font.pixelSize: root.compact ? 18 : 13
                    Accessible.name: qsTr("Настройки движения")
                    onClicked: motionMenu.open()
                    Basic.Menu {
                        id: motionMenu
                        y: motionButton.height + 4
                        Basic.MenuItem {
                            text: qsTr("Уменьшить движение")
                            checkable: true
                            checked: root.reduceMotion
                            onToggled: root.reduceMotion = checked
                        }
                    }
                }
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
                Layout.fillWidth: root.compact
                Layout.preferredWidth: 208
                Layout.fillHeight: true
                visible: !root.compact || !root.compactChannelOpen
                color: root.navigationSurface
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

            Rectangle {
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                visible: !root.compact || !root.compactChannelOpen
                color: root.outline
            }

            Rectangle {
                Layout.fillWidth: root.compact
                Layout.preferredWidth: 226
                Layout.fillHeight: true
                visible: !root.compact || !root.compactChannelOpen
                color: root.surface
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
                                onClicked: {
                                    channelList.currentIndex = index
                                    root.openChannel(itemId)
                                }
                                required property int index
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

            Rectangle {
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                visible: !root.compact
                color: root.outline
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: !root.compact || root.compactChannelOpen
                color: root.conversationSurface
                ColumnLayout {
                    anchors.fill: parent
                    spacing: 0
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 60
                        visible: root.compact || root.communities.channelType === "text"
                        color: root.surface
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: root.compact ? 12 : 20
                            anchors.rightMargin: root.compact ? 12 : 20
                            spacing: 8
                            AppButton {
                                id: backToChannels
                                objectName: "backToChannelsButton"
                                visible: root.compact
                                text: "‹"
                                font.pixelSize: 20
                                Accessible.name: qsTr("К списку каналов")
                                onClicked: root.closeChannelPane()
                            }
                            Rectangle {
                                visible: root.communities.channelType === "text"
                                Layout.preferredWidth: 34
                                Layout.preferredHeight: 34
                                radius: 11
                                color: root.selectedSurface
                                Text {
                                    anchors.centerIn: parent
                                    text: "#"
                                    color: root.accent
                                    font.pixelSize: 19
                                    font.weight: Font.DemiBold
                                }
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    Layout.fillWidth: true
                                    text: root.communities.channelName || qsTr("Каналы")
                                    textFormat: Text.PlainText
                                    elide: Text.ElideRight
                                    color: root.foreground
                                    font.pixelSize: 16
                                    font.weight: Font.DemiBold
                                }
                                Text {
                                    Layout.fillWidth: true
                                    visible: text.length > 0
                                    text: root.communities.communityName
                                    textFormat: Text.PlainText
                                    elide: Text.ElideRight
                                    color: root.secondary
                                    font.pixelSize: 11
                                }
                            }
                            AppButton {
                                objectName: "loadOlderMessagesButton"
                                visible: root.communities.channelType === "text" && (root.chat.hasOlder || root.chat.loadingOlder)
                                enabled: !root.chat.loadingOlder && !root.chat.loading
                                text: root.chat.loadingOlder ? qsTr("Загрузка…") : qsTr("Раньше")
                                Accessible.name: qsTr("Загрузить предыдущие сообщения")
                                onClicked: root.chat.loadOlder()
                            }
                            AppButton {
                                objectName: "reloadMessagesButton"
                                visible: root.communities.channelType === "text"
                                enabled: !root.chat.loading && !root.chat.loadingOlder
                                text: qsTr("Обновить")
                                Accessible.name: qsTr("Обновить сообщения")
                                onClicked: root.chat.reload()
                            }
                        }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        visible: root.compact || root.communities.channelType === "text"
                        color: root.outline
                    }
                    Item {
                        id: paneBody
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        OpacityAnimator {
                            id: paneReveal
                            target: paneBody
                            from: 0.55
                            to: 1
                            duration: 150
                            easing.type: Easing.OutCubic
                        }
                        ColumnLayout {
                            anchors.fill: parent
                            visible: root.communities.channelType === "text"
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
                                    topMargin: 16
                                    bottomMargin: 10
                                    clip: true
                                    spacing: 8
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
                                            x: message.ownMessage ? parent.width - width - 18 : 18
                                            width: Math.min(
                                                Math.ceil(Math.max(messageBody.implicitWidth, messageMeta.implicitWidth)) + 27,
                                                560, parent.width * 0.78)
                                            height: bubbleContents.implicitHeight + 20
                                            radius: 15
                                            color: message.ownMessage ? root.selectedSurface : root.surface
                                            border.color: message.ownMessage ? "#cdddf9" : root.outline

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
                                    color: "transparent"
                                    border.color: root.accent
                                    border.width: 2
                                    visible: messageList.activeFocus
                                }

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    width: Math.min(290, parent.width - 40)
                                    visible: messageList.count === 0
                                    spacing: 10
                                    Text {
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignHCenter
                                        wrapMode: Text.Wrap
                                        color: root.foreground
                                        font.pixelSize: 18
                                        font.weight: Font.DemiBold
                                        text: root.chat.loading ? qsTr("Загружаем сообщения…")
                                            : root.chat.historyError.length ? qsTr("Не удалось загрузить историю")
                                            : qsTr("Сообщений пока нет")
                                    }
                                    EmptyLabel {
                                        Layout.fillWidth: true
                                        horizontalAlignment: Text.AlignHCenter
                                        visible: !root.chat.loading
                                        text: root.chat.historyError || qsTr("Напишите первое сообщение в канале.")
                                        color: root.chat.historyError.length ? root.danger : root.secondary
                                    }
                                    AppButton {
                                        Layout.alignment: Qt.AlignHCenter
                                        visible: !root.chat.loading && root.chat.historyError.length > 0
                                        text: qsTr("Повторить")
                                        onClicked: root.chat.reload()
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: composerLayout.implicitHeight + 20
                                color: root.surface
                                Rectangle {
                                    anchors.top: parent.top
                                    width: parent.width
                                    height: 1
                                    color: root.outline
                                }
                                ColumnLayout {
                                    id: composerLayout
                                    anchors.fill: parent
                                    anchors.leftMargin: 14
                                    anchors.rightMargin: 14
                                    anchors.topMargin: 10
                                    anchors.bottomMargin: 10
                                    spacing: 7
                                    EmptyLabel {
                                        Layout.fillWidth: true
                                        visible: messageList.count > 0 && root.chat.historyError.length > 0
                                        text: root.chat.historyError
                                        color: root.danger
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true
                                        visible: root.chat.sendError.length > 0
                                        EmptyLabel {
                                            Layout.fillWidth: true
                                            text: root.chat.sendError
                                            color: root.danger
                                        }
                                        AppButton {
                                            objectName: "retrySendMessageButton"
                                            visible: root.chat.sendFailed
                                            enabled: !root.chat.sending
                                            text: qsTr("Повторить")
                                            onClicked: root.chat.retrySend()
                                        }
                                    }
                                    EmptyLabel {
                                        Layout.fillWidth: true
                                        visible: composer.overLimit
                                        color: root.danger
                                        text: qsTr("Длина сообщения не должна превышать 2000 символов.")
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8
                                        Basic.ScrollView {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: Math.min(100, Math.max(43, composer.implicitHeight))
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
                                                leftPadding: 13
                                                rightPadding: 13
                                                topPadding: 11
                                                bottomPadding: 11
                                                background: Rectangle {
                                                    radius: 13
                                                    color: root.navigationSurface
                                                    border.width: composer.activeFocus ? 2 : 1
                                                    border.color: composer.activeFocus ? root.accent : root.outline
                                                }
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
                                        AppButton {
                                            id: sendButton
                                            objectName: "sendMessageButton"
                                            Layout.alignment: Qt.AlignBottom
                                            Layout.preferredHeight: 43
                                            primary: true
                                            enabled: root.chat.channelId.length > 0 && !root.chat.sending
                                                && !composer.overLimit && composer.text.trim().length > 0
                                            text: root.chat.sending ? qsTr("Отправляем…") : qsTr("Отправить")
                                            onClicked: root.chat.send()
                                        }
                                    }
                                }
                            }
                        }
                        ColumnLayout {
                            anchors.centerIn: parent
                            width: Math.min(360, parent.width - 44)
                            visible: root.communities.channelType !== "text"
                            spacing: 12
                            Rectangle {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: 64
                                Layout.preferredHeight: 64
                                radius: 19
                                color: root.selectedSurface
                                VoiceMark {
                                    anchors.centerIn: parent
                                    width: 37
                                    height: 37
                                    ink: root.accent
                                    face: "transparent"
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
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: notices.implicitHeight + 16
            visible: root.communities.voiceActive || root.communities.status.length > 0
                || root.communities.audioError.length > 0 || root.communities.voiceStatus.length > 0
            color: root.surface
            Rectangle {
                width: parent.width
                height: 1
                color: root.outline
            }
            ColumnLayout {
                id: notices
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                anchors.topMargin: 8
                anchors.bottomMargin: 8
                spacing: 5
                RowLayout {
                    Layout.fillWidth: true
                    visible: root.communities.voiceActive || root.communities.voiceStatus.length > 0
                    VoiceMark {
                        Layout.preferredWidth: 32
                        Layout.preferredHeight: 32
                        visible: root.communities.voiceActive
                        ink: root.communities.microphoneEnabled ? "#15663f" : root.secondary
                        face: root.communities.microphoneEnabled ? "#dcf3e7" : root.selectedSurface
                        Behavior on face {
                            enabled: !root.reduceMotion
                            ColorAnimation { duration: 120 }
                        }
                    }
                    EmptyLabel {
                        objectName: "voiceStatusLabel"
                        Layout.fillWidth: true
                        visible: text.length > 0
                        text: root.communities.voiceStatus
                        color: root.communities.voiceActive ? root.foreground : root.danger
                    }
                    AppButton {
                        objectName: "voiceMicrophoneButton"
                        visible: root.communities.voiceActive
                        text: root.communities.microphoneEnabled ? qsTr("Выключить микрофон")
                            : qsTr("Включить микрофон")
                        enabled: root.communities.canToggleMicrophone
                        onClicked: root.communities.toggleMicrophone()
                    }
                    AppButton {
                        objectName: "leaveVoiceButton"
                        visible: root.communities.voiceActive
                        text: qsTr("Выйти")
                        Accessible.name: qsTr("Выйти из голосового канала")
                        onClicked: root.communities.leaveVoice()
                    }
                }
                EmptyLabel {
                    Layout.fillWidth: true
                    visible: text.length > 0
                    text: root.communities.audioError || root.communities.status
                    color: root.danger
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
            radius: 16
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
                    radius: 11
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
