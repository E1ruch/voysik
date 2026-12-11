import QtQuick
import "Theme.js" as Theme

Canvas {
    id: avatar

    readonly property url artwork: Qt.resolvedUrl("assets/community-planet.png")

    smooth: true
    antialiasing: true
    Accessible.ignored: true

    Component.onCompleted: loadImage(artwork)
    onImageLoaded: requestPaint()

    onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        ctx.clearRect(0, 0, width, height)
        ctx.beginPath()
        ctx.arc(width / 2, height / 2, Math.min(width, height) / 2, 0, Math.PI * 2)
        ctx.clip()
        if (isImageLoaded(artwork)) {
            ctx.drawImage(artwork, 0, 0, width, height)
        } else {
            ctx.fillStyle = Theme.surface
            ctx.fillRect(0, 0, width, height)
        }
    }
}
