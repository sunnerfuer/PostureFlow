import QtQuick
import "../theme" as Style

Item {
    id: root
    property var values: [4,6,3,2,4,3,2]
    property var labels: ["Пн","Вт","Ср","Чт","Пт","Сб","Вс"]
    property real axisMaximum: 8
    property int labelStride: 1
    property color barColor: Style.Theme.peach

    Canvas {
        id: canvas
        anchors.fill: parent
        onPaint: {
            var ctx=getContext("2d"); ctx.clearRect(0,0,width,height)
            var left=40,right=14,top=8,bottom=24,w=width-left-right,h=height-top-bottom
            if (w <= 0 || h <= 0 || !root.values || root.values.length === 0) return
            var max=Math.max(1, root.axisMaximum)
            ctx.strokeStyle="#ECEAE5"; ctx.fillStyle="#69708D"; ctx.font="10px '" + Style.Theme.fontFamily + "'"
            for(var t=0;t<=4;t++){
                var y=top+h-h*t/4
                ctx.beginPath();ctx.moveTo(left,y);ctx.lineTo(left+w,y);ctx.stroke()
                ctx.textAlign="right";ctx.fillText(max*t/4,left-7,y+3)
            }
            var step=w/root.values.length
            for(var i=0;i<root.values.length;i++){
                var bw=Math.min(32,step*0.56),x=left+i*step+(step-bw)/2,bh=h*root.values[i]/max,yb=top+h-bh
                ctx.fillStyle=root.barColor
                if(bh > 0 && ctx.roundRect){ctx.beginPath();ctx.roundRect(x,yb,bw,bh,4);ctx.fill()}else if(bh > 0){ctx.fillRect(x,yb,bw,bh)}
                ctx.fillStyle="#69708D";ctx.textAlign="center";if (root.labelStride <= 1 || i === root.values.length-1 || (i % root.labelStride === 0 && i < root.values.length-root.labelStride))
                    ctx.fillText(root.labels[i],x+bw/2,top+h+16)
            }
        }
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onVisibleChanged: if (visible) requestPaint()
    }
    onValuesChanged: canvas.requestPaint()
    onLabelsChanged: canvas.requestPaint()
    onAxisMaximumChanged: canvas.requestPaint()
    onLabelStrideChanged: canvas.requestPaint()
    onBarColorChanged: canvas.requestPaint()
}
