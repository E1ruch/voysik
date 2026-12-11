import QtQuick
import "Theme.js" as Theme

Canvas {
    id: glyph

    required property string name
    property color ink: Theme.icon

    implicitWidth: 20
    implicitHeight: 20
    antialiasing: true
    Accessible.ignored: true

    onNameChanged: requestPaint()
    onInkChanged: requestPaint()
    onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        ctx.clearRect(0, 0, width, height)
        ctx.scale(width / 24, height / 24)
        ctx.strokeStyle = ink
        ctx.lineWidth = 1.28
        ctx.lineCap = "round"
        ctx.lineJoin = "round"

        function line(points) {
            ctx.moveTo(points[0], points[1])
            for (let i = 2; i < points.length; i += 2)
                ctx.lineTo(points[i], points[i + 1])
        }

        function circle(x, y, radius) {
            ctx.moveTo(x + radius, y)
            ctx.arc(x, y, radius, 0, Math.PI * 2)
        }

        function microphone() {
            ctx.moveTo(9, 6)
            ctx.arc(12, 6, 3, Math.PI, 0, false)
            ctx.lineTo(15, 11)
            ctx.arc(12, 11, 3, 0, Math.PI, false)
            ctx.closePath()
            ctx.moveTo(6, 11)
            ctx.bezierCurveTo(6, 19, 18, 19, 18, 11)
            line([12, 17, 12, 21])
            line([9, 21, 15, 21])
        }

        ctx.beginPath()
        switch (name) {
        case "add":
            line([12, 5, 12, 19])
            line([5, 12, 19, 12])
            break
        case "link":
            ctx.moveTo(10, 7)
            ctx.lineTo(12, 5)
            ctx.bezierCurveTo(16, 1, 23, 8, 19, 12)
            ctx.lineTo(16, 15)
            ctx.bezierCurveTo(14, 17, 11, 16, 10, 14)
            ctx.moveTo(14, 17)
            ctx.lineTo(12, 19)
            ctx.bezierCurveTo(8, 23, 1, 16, 5, 12)
            ctx.lineTo(8, 9)
            ctx.bezierCurveTo(10, 7, 13, 8, 14, 10)
            break
        case "invite":
            circle(9, 7, 3)
            ctx.moveTo(3, 20)
            ctx.lineTo(3, 18)
            ctx.bezierCurveTo(3, 12, 15, 12, 15, 18)
            ctx.lineTo(15, 20)
            line([16, 10, 22, 10])
            line([19, 7, 19, 13])
            break
        case "profile":
            circle(12, 12, 9)
            circle(12, 9, 2.7)
            ctx.moveTo(6.6, 18.7)
            ctx.bezierCurveTo(7.5, 13, 16.5, 13, 17.4, 18.7)
            break
        case "settings":
            for (let row = 0; row < 3; ++row) {
                const y = 5 + row * 7
                const x = row === 1 ? 15 : 8
                line([3, y, x - 2, y])
                line([x + 2, y, 21, y])
                circle(x, y, 2)
            }
            break
        case "reload":
            ctx.arc(12, 12, 7.5, -0.75, 4.65, false)
            line([19.2, 4.5, 19.2, 9.3, 14.4, 9.3])
            break
        case "text":
            line([10, 3.5, 7, 20.5])
            line([17, 3.5, 14, 20.5])
            line([4.5, 9, 20, 9])
            line([3.5, 15, 19, 15])
            break
        case "voice":
            line([4, 9, 8, 9, 13, 5, 13, 19, 8, 15, 4, 15, 4, 9])
            ctx.moveTo(16, 9)
            ctx.quadraticCurveTo(19, 12, 16, 15)
            ctx.moveTo(18.5, 6.5)
            ctx.quadraticCurveTo(24, 12, 18.5, 17.5)
            break
        case "back":
            line([14.5, 5.5, 8, 12, 14.5, 18.5])
            break
        case "close":
            line([6, 6, 18, 18])
            line([18, 6, 6, 18])
            break
        case "history":
            line([5.5, 11, 12, 4.5, 18.5, 11])
            line([12, 4.5, 12, 19.5])
            break
        case "send":
            line([21, 3, 17, 21, 11, 13, 3, 9, 21, 3, 11, 13])
            break
        case "microphone":
        case "muted":
            microphone()
            if (name === "muted")
                line([3.5, 3.5, 20.5, 20.5])
            break
        case "leave":
            line([10, 4, 5, 4, 5, 20, 10, 20])
            line([9, 12, 21, 12, 17, 8])
            line([21, 12, 17, 16])
            break
        case "visible":
        case "hidden":
            ctx.moveTo(3, 12)
            ctx.bezierCurveTo(7, 4.5, 17, 4.5, 21, 12)
            ctx.bezierCurveTo(17, 19.5, 7, 19.5, 3, 12)
            circle(12, 12, 2.6)
            if (name === "hidden")
                line([4, 4, 20, 20])
            break
        }
        ctx.stroke()
    }
}
