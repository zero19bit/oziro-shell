import QtQuick

Canvas {
    id: graph
    required property var samples
    required property color ink
    required property color grid
    implicitHeight: 34
    onSamplesChanged: requestPaint()
    onInkChanged: requestPaint()
    onGridChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
        const ctx = getContext("2d");
        ctx.clearRect(0, 0, width, height);
        ctx.strokeStyle = grid;
        ctx.lineWidth = 1;
        ctx.beginPath();
        ctx.moveTo(0, height / 2);
        ctx.lineTo(width, height / 2);
        ctx.stroke();
        if (samples.length < 2) return;
        ctx.strokeStyle = ink;
        ctx.lineWidth = 2;
        ctx.beginPath();
        for (let i = 0; i < samples.length; ++i) {
            const x = i * (width - 2) / (samples.length - 1) + 1;
            const y = 1 + (height - 2) * (1 - Math.max(0, Math.min(1, samples[i])));
            if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
        }
        ctx.stroke();
    }
}
