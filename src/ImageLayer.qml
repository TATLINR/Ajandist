import QtQuick

// Pictures and picture stickers of the open day. Positions and widths are
// fractions of the page. Vector stickers are re-drawn at the size shown,
// so they stay sharp however large they are made.
Item {
    id: imageLayer

    Repeater {
        model: backend.images
        delegate: PageObject {
            id: frame
            required property var modelData
            required property int index
            objectName: "pageImage"
            kind: "image"
            objectIndex: index
            pageLayer: imageLayer
            readonly property bool vector: modelData.file.endsWith(".svg")
            xFraction: modelData.x
            yFraction: modelData.y
            liveWidth: modelData.w * imageLayer.width
            aspect: picture.implicitWidth > 0 ? picture.implicitHeight / picture.implicitWidth : 0.75
            minimumWidth: imageLayer.width * 0.06
            removeTip: qsTr("Remove picture")
            onMoved: (x, y) => backend.moveImage(index, x, y)
            onResized: width => backend.resizeImage(index, width / imageLayer.width)
            onRemoveRequested: backend.removeImage(index)

            Image {
                id: picture
                anchors.fill: parent
                source: backend.dataUrl + modelData.file
                // Re-render vectors in 64 px steps rather than every pixel.
                sourceSize.width: frame.vector ? Math.ceil(frame.width * 1.5 / 64) * 64 : -1
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                smooth: true
                mipmap: !frame.vector
            }
        }
    }
}
