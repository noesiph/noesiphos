import QtQuick

Canvas {
    id: c
    property color stripeColor: Theme.c("#33ffffff")
    property real stripeWidth: 14
    property real gap: 22

    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onStripeColorChanged: requestPaint()
    onStripeWidthChanged: requestPaint()
    onGapChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        ctx.clearRect(0, 0, width, height)
        ctx.fillStyle = stripeColor
        const step = stripeWidth + gap
        const h = height
        for (let x = -h; x < width; x += step) {
            ctx.beginPath()
            ctx.moveTo(x, h)
            ctx.lineTo(x + stripeWidth, h)
            ctx.lineTo(x + stripeWidth + h, 0)
            ctx.lineTo(x + h, 0)
            ctx.closePath()
            ctx.fill()
        }
    }
}
