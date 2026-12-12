import QtQuick

// Pictures and picture stickers of the open day. Positions and widths are
// fractions of the page. Vector stickers are re-drawn at the size shown,
// so they stay sharp however large they are made.
Item {
    id: imageLayer

    signal layoutChanged()

    function photoObstacles() {
        const list = []
        for (let i = 0; i < imageRepeater.count; ++i) {
            const it = imageRepeater.itemAt(i)
            if (it && !it.vector && it.bboxWidth > 1 && it.bboxHeight > 1)
                list.push({x: it.bboxLeft, y: it.bboxTop, w: it.bboxWidth, h: it.bboxHeight})
        }
        return list
    }

    readonly property var frameStyles: ["none", "polaroid", "classic", "vintage", "tape", "dark"]
    readonly property var frameNames: [
        qsTr("No frame"), qsTr("Polaroid"), qsTr("Classic"),
        qsTr("Vintage"), qsTr("Taped"), qsTr("Dark frame")
    ]

    Repeater {
        id: imageRepeater
        model: backend.images
        onCountChanged: imageLayer.layoutChanged()
        delegate: PageObject {
            id: frame
            required property var modelData
            required property int index
            objectName: "pageImage"
            kind: "image"
            objectIndex: index
            pageLayer: imageLayer
            readonly property bool vector: modelData.file.endsWith(".svg")
            readonly property string frameStyle: modelData.frame || "none"
            readonly property real padSide: frameStyle === "polaroid" ? 0.06
                                          : frameStyle === "classic" ? 0.055
                                          : frameStyle === "vintage" ? 0.07
                                          : frameStyle === "tape" ? 0.04
                                          : frameStyle === "dark" ? 0.065 : 0
            readonly property real padTop: padSide
            readonly property real padBottom: frameStyle === "polaroid" ? 0.22 : padSide
            readonly property real imgRatio: picture.implicitWidth > 0
                                             ? picture.implicitHeight / picture.implicitWidth : 0.75
            xFraction: modelData.x
            yFraction: modelData.y
            liveWidth: modelData.w * imageLayer.width
            aspect: padTop + padBottom + (1 - 2 * padSide) * imgRatio
            minimumWidth: imageLayer.width * 0.06
            rotatable: true
            liveRotation: modelData.r || 0
            removeTip: qsTr("Remove picture")
            onMoved: (x, y) => backend.moveImage(index, x, y)
            onResized: width => backend.resizeImage(index, width / imageLayer.width)
            onRotated: angle => backend.rotateImage(index, angle)
            onRemoveRequested: backend.removeImage(index)
            onBboxLeftChanged: if (!vector) imageLayer.layoutChanged()
            onBboxTopChanged: if (!vector) imageLayer.layoutChanged()
            onBboxWidthChanged: if (!vector) imageLayer.layoutChanged()
            onBboxHeightChanged: if (!vector) imageLayer.layoutChanged()
            Component.onCompleted: if (!vector) imageLayer.layoutChanged()

            tools: frame.vector ? null : frameTools

            Component {
                id: frameTools
                Row {
                    spacing: 2
                    Repeater {
                        model: imageLayer.frameStyles
                        delegate: ToolbarButton {
                            objectName: "frameButton_" + modelData
                            tip: imageLayer.frameNames[index]
                            checked: frame.frameStyle === modelData
                            onClicked: backend.setImageFrame(frame.objectIndex, modelData)
                            contentItem: Item {
                                // Small icon preview of each frame style.
                                Rectangle {
                                    anchors.centerIn: parent
                                    width: 16
                                    height: modelData === "polaroid" ? 18 : 15
                                    radius: 2
                                    color: modelData === "none" ? "transparent"
                                         : modelData === "dark" ? "#26262b"
                                         : modelData === "vintage" ? "#f4ecdc"
                                         : "#faf8f3"
                                    border.width: modelData === "none" ? 1 : (modelData === "vintage" ? 1.5 : 1)
                                    border.color: modelData === "none" ? Qt.rgba(1, 1, 1, 0.5)
                                                : modelData === "vintage" ? "#c8a66a"
                                                : modelData === "dark" ? "#4b4b55"
                                                : "#d4cec2"
                                    Rectangle {
                                        anchors.fill: parent
                                        anchors.leftMargin: modelData === "none" ? 2 : 2.5
                                        anchors.rightMargin: modelData === "none" ? 2 : 2.5
                                        anchors.topMargin: modelData === "none" ? 2 : 2.5
                                        anchors.bottomMargin: modelData === "polaroid" ? 5 : (modelData === "none" ? 2 : 2.5)
                                        radius: 1
                                        color: modelData === "none" ? Qt.rgba(1, 1, 1, 0.22) : "#6e86a8"
                                    }
                                    Rectangle {
                                        visible: modelData === "tape"
                                        width: 8
                                        height: 3
                                        radius: 1
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        y: -1.5
                                        rotation: -6
                                        color: "#e6cfa0"
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Soft drop shadow behind framed photos.
            Rectangle {
                visible: frame.frameStyle !== "none"
                anchors.fill: parent
                anchors.leftMargin: 3
                anchors.topMargin: 5
                anchors.rightMargin: -3
                anchors.bottomMargin: -5
                radius: frame.frameStyle === "polaroid" ? 3 : 4
                color: "#000000"
                opacity: win.darkPage ? 0.45 : 0.24
            }

            // Outer frame mat / backing.
            Rectangle {
                visible: frame.frameStyle !== "none"
                anchors.fill: parent
                radius: frame.frameStyle === "polaroid" ? 3 : 4
                color: frame.frameStyle === "dark" ? "#1d1d22"
                     : frame.frameStyle === "vintage" ? "#efe4cc"
                     : "#ffffff"
                border.width: frame.frameStyle === "vintage" ? 3
                            : frame.frameStyle === "classic" || frame.frameStyle === "dark" ? 2
                            : 1.5
                border.color: frame.frameStyle === "dark" ? "#3b3b44"
                            : frame.frameStyle === "vintage" ? "#b68b44"
                            : frame.frameStyle === "classic" ? "#b8ae9c"
                            : "#cfc6b6"
            }

            // Inner accent hairline around the photo.
            Rectangle {
                visible: frame.frameStyle !== "none" && frame.frameStyle !== "tape"
                anchors.fill: picture
                anchors.margins: frame.frameStyle === "vintage" ? -3 : -1.5
                color: "transparent"
                border.width: 1
                border.color: frame.frameStyle === "vintage" ? "#8f6a2e"
                            : frame.frameStyle === "dark" ? "#f2eadc"
                            : "#ded6c8"
            }

            Image {
                id: picture
                anchors.fill: parent
                anchors.leftMargin: frame.padSide * frame.width
                anchors.rightMargin: frame.padSide * frame.width
                anchors.topMargin: frame.padTop * frame.width
                anchors.bottomMargin: frame.padBottom * frame.width
                source: backend.dataUrl + modelData.file
                // Re-render vectors in 64 px steps rather than every pixel.
                sourceSize.width: frame.vector ? Math.ceil(frame.width * 1.5 / 64) * 64 : -1
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                smooth: true
                mipmap: !frame.vector
            }

            // Translucent washi-tape corners for the "tape" frame.
            Rectangle {
                visible: frame.frameStyle === "tape"
                width: Math.max(24, frame.width * 0.24)
                height: Math.max(9, frame.width * 0.085)
                x: -width * 0.18
                y: -height * 0.2
                rotation: -28
                radius: 1
                color: Qt.rgba(0.91, 0.82, 0.62, 0.78)
                border.color: Qt.rgba(0.75, 0.64, 0.44, 0.45)
                border.width: 1
            }
            Rectangle {
                visible: frame.frameStyle === "tape"
                width: Math.max(24, frame.width * 0.24)
                height: Math.max(9, frame.width * 0.085)
                x: frame.width - width * 0.82
                y: -height * 0.2
                rotation: 28
                radius: 1
                color: Qt.rgba(0.91, 0.82, 0.62, 0.78)
                border.color: Qt.rgba(0.75, 0.64, 0.44, 0.45)
                border.width: 1
            }
        }
    }
}
