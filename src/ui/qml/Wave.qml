import QtQuick

// A wavy line, as under a misspelt word: `color` along the item's width, 4 px high.
Canvas {
    id: wave
    property color color: "red"
    height: 4
    onWidthChanged: requestPaint()
    onColorChanged: requestPaint()
    onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        ctx.strokeStyle = wave.color
        ctx.lineWidth = 1
        ctx.beginPath()
        for (let x = 0; x <= width; x += 2)
            ctx.lineTo(x, (x / 2) % 2 === 0 ? 3.2 : 0.8)
        ctx.stroke()
    }
}
