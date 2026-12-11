import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as Basic
import QtQuick.Shapes
import "Theme.js" as Theme

Window {
    id: root
    required property var account
    width: 940
    height: 610
    minimumWidth: 440
    minimumHeight: 550
    title: "Voysik"
    color: Theme.panel
    palette.toolTipBase: Theme.panel
    palette.toolTipText: Theme.foreground
    palette.dark: Theme.outline

    readonly property color foreground: Theme.foreground
    readonly property color secondary: Theme.secondary
    readonly property color accent: Theme.accent
    readonly property bool compact: width < 755
    property bool registering: false
    property bool showingPassword: false

    function submit() {
        if (!primary.enabled)
            return
        const value = password.text
        password.clear()
        showingPassword = false
        if (registering)
            account.createAccount(email.text, value)
        else
            account.signIn(email.text, value)
    }

    onVisibleChanged: {
        if (visible) {
            email.forceActiveFocus()
        } else {
            password.clear()
            showingPassword = false
            registering = false
        }
    }

    component LoginField: Basic.TextField {
        id: field
        Layout.fillWidth: true
        implicitHeight: 52
        leftPadding: 15
        rightPadding: 14
        selectByMouse: true
        hoverEnabled: true
        font.pixelSize: 15
        color: root.foreground
        placeholderTextColor: Theme.secondary
        selectionColor: Theme.selection
        selectedTextColor: Theme.foreground
        background: Rectangle {
            radius: 11
            color: field.activeFocus ? Theme.hover : Theme.surface
            border.width: 1
            border.color: field.activeFocus ? root.accent : field.hovered ? Theme.secondary : Theme.outline
            Behavior on color { ColorAnimation { duration: Theme.quickMotion } }
            Behavior on border.color { ColorAnimation { duration: Theme.quickMotion } }
        }
    }

    component QuietButton: Basic.Button {
        id: quiet
        hoverEnabled: true
        implicitHeight: 38
        leftPadding: 9
        rightPadding: 9
        font.pixelSize: 13
        font.weight: Font.DemiBold
        contentItem: Text {
            text: quiet.text
            font: quiet.font
            color: quiet.enabled ? root.accent : Theme.mutedIcon
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: 8
            color: quiet.down ? Theme.pressed : quiet.hovered ? Theme.hover : "transparent"
            border.width: quiet.visualFocus ? 1 : 0
            border.color: root.accent
            Behavior on color { ColorAnimation { duration: Theme.quickMotion } }
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: root.compact ? 28 : 20
        spacing: 0

        Rectangle {
            id: hero
            visible: !root.compact
            Layout.preferredWidth: 390
            Layout.fillHeight: true
            radius: 22
            clip: true
            border.width: 1
            border.color: Theme.outline
            gradient: Gradient {
                GradientStop { position: 0; color: Theme.surface }
                GradientStop { position: 0.62; color: Theme.panel }
                GradientStop { position: 1; color: Theme.background }
            }

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeWidth: 0
                    fillGradient: RadialGradient {
                        centerX: hero.width * 0.47
                        centerY: hero.height * 0.45
                        focalX: centerX
                        focalY: centerY
                        centerRadius: 225
                        GradientStop { position: 0; color: Theme.selection }
                        GradientStop { position: 0.56; color: Theme.surface }
                        GradientStop { position: 1; color: "transparent" }
                    }
                    startX: 0
                    startY: 0
                    PathLine { x: hero.width; y: 0 }
                    PathLine { x: hero.width; y: hero.height }
                    PathLine { x: 0; y: hero.height }
                    PathLine { x: 0; y: 0 }
                }
            }
            Row {
                x: 26
                y: 26
                spacing: 11
                VoiceMark { width: 34; height: 34 }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Voysik"
                    font.pixelSize: 24
                    font.weight: Font.Bold
                    color: root.foreground
                }
            }

            Item {
                id: orbit
                width: 350
                height: 280
                anchors.horizontalCenter: parent.horizontalCenter
                y: Math.round(hero.height * 0.44 - height / 2)
                Repeater {
                    model: [156, 210, 264, 318]
                    Rectangle {
                        required property int modelData
                        width: modelData
                        height: width
                        radius: width / 2
                        anchors.centerIn: parent
                        color: "transparent"
                        border.width: 1
                        border.color: "#335886aa"
                    }
                }
                Rectangle {
                    width: 305
                    height: 144
                    anchors.centerIn: parent
                    radius: height / 2
                    rotation: -32
                    color: "transparent"
                    border.width: 1
                    border.color: "#705a8dbc"
                }
                Rectangle {
                    width: 6
                    height: 6
                    x: 293
                    y: 72
                    radius: 3
                    color: Theme.secondary
                }
                Rectangle {
                    width: 5
                    height: 5
                    x: 46
                    y: 189
                    radius: 3
                    color: Theme.accent
                }
                VoiceMark {
                    width: 120
                    height: 120
                    anchors.centerIn: parent
                    face: Theme.action
                    rotation: -9
                }
            }

            Column {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 28
                spacing: 9
                Text {
                    width: parent.width
                    text: qsTr("Связь для\nтвоей команды")
                    color: root.foreground
                    font.pixelSize: 35
                    font.weight: Font.DemiBold
                    lineHeight: 1.02
                }
                Text {
                    width: parent.width
                    text: qsTr("Голосовые комнаты и чат для игр")
                    wrapMode: Text.WordWrap
                    color: root.secondary
                    font.pixelSize: 14
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            ColumnLayout {
                width: Math.min(364, parent.width - (root.compact ? 0 : 56))
                anchors.centerIn: parent
                spacing: 0

                Row {
                    visible: root.compact
                    Layout.bottomMargin: 22
                    spacing: 10
                    VoiceMark { width: 34; height: 34 }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Voysik"
                        color: root.foreground
                        font.pixelSize: 24
                        font.weight: Font.Bold
                    }
                }

                Text {
                    Layout.fillWidth: true
                    Layout.bottomMargin: 29
                    text: root.registering ? qsTr("Создать аккаунт") : qsTr("Войти в Voysik")
                    font.pixelSize: 35
                    font.weight: Font.DemiBold
                    color: root.foreground
                }
                Text {
                    Layout.bottomMargin: 8
                    text: qsTr("Почта")
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                    color: root.foreground
                }
                LoginField {
                    id: email
                    objectName: "loginEmail"
                    Layout.bottomMargin: 18
                    Accessible.name: qsTr("Почта")
                    placeholderText: "player@example.com"
                    maximumLength: 254
                    inputMethodHints: Qt.ImhEmailCharactersOnly | Qt.ImhNoAutoUppercase
                    enabled: !root.account.busy
                    onAccepted: password.forceActiveFocus()
                }
                Text {
                    Layout.bottomMargin: 8
                    text: qsTr("Пароль")
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                    color: root.foreground
                }
                LoginField {
                    id: password
                    objectName: "loginPassword"
                    Accessible.name: qsTr("Пароль")
                    placeholderText: root.registering ? qsTr("Минимум 15 символов") : qsTr("Ваш пароль")
                    maximumLength: 256
                    rightPadding: reveal.width + 13
                    echoMode: root.showingPassword ? TextInput.Normal : TextInput.Password
                    inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                    enabled: !root.account.busy
                    onAccepted: root.submit()
                    IconButton {
                        id: reveal
                        objectName: "loginPasswordVisibility"
                        anchors.right: parent.right
                        anchors.rightMargin: 5
                        anchors.verticalCenter: parent.verticalCenter
                        glyph: root.showingPassword ? "hidden" : "visible"
                        text: root.showingPassword ? qsTr("Скрыть пароль") : qsTr("Показать пароль")
                        onClicked: root.showingPassword = !root.showingPassword
                    }
                }
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.max(34, feedback.implicitHeight + 10)
                    Text {
                        id: feedback
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        wrapMode: Text.WordWrap
                        text: root.account.status
                        Accessible.name: text
                        color: Theme.danger
                        font.pixelSize: 13
                    }
                }
                Basic.Button {
                    id: primary
                    objectName: "loginSubmit"
                    Layout.fillWidth: true
                    Layout.preferredHeight: 51
                    hoverEnabled: true
                    enabled: !root.account.busy && email.text.trim().includes("@") &&
                        password.text.length >= (root.registering ? 15 : 1)
                    text: root.account.busy ? qsTr("Подождите…")
                        : root.registering ? qsTr("Создать аккаунт") : qsTr("Войти")
                    font.pixelSize: 15
                    font.weight: Font.Bold
                    contentItem: Text {
                        text: primary.text
                        font: primary.font
                        color: primary.enabled ? Theme.onAction : Theme.secondary
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    background: Rectangle {
                        radius: 11
                        color: !primary.enabled ? Theme.hover : primary.down ? Theme.actionPressed
                            : primary.hovered ? Theme.actionHover : Theme.action
                        border.width: primary.visualFocus ? 1 : 0
                        border.color: Theme.foreground
                        Behavior on color { ColorAnimation { duration: Theme.quickMotion } }
                    }
                    onClicked: root.submit()
                }
                QuietButton {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 12
                    visible: root.account.registrationOpen
                    enabled: !root.account.busy
                    text: root.registering ? qsTr("Уже есть аккаунт? Войти") : qsTr("Создать аккаунт")
                    onClicked: {
                        root.registering = !root.registering
                        root.showingPassword = false
                        password.clear()
                        email.forceActiveFocus()
                    }
                }
            }
        }
    }
}
