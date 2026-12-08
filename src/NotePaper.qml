import QtQuick

// One note card: the paper itself and what holds it on the page (a pin,
// clip, tape, star or bow). Everything is sized from the width, so the
// same card works as a 60 px preview and as a half-page note.
Item {
    id: paper

    property string style: "lined"
    property string deco: "none"
    property url imageSource: ""
    // Area left free for writing, in the card's own pixels.
    readonly property real lineGap: Math.max(6, height / 7)
    readonly property real writeLeft: style === "picture" ? width * 0.16
                                    : style === "spiral" ? width * 0.17
                                    : style === "lined" ? width * 0.17 : width * 0.08
    // Where the first ruled line is drawn.
    readonly property real firstRule: lineGap * 2.5 - 1
    readonly property real writeTop: style === "picture" ? height * 0.2 : lineGap * 1.5
    readonly property real writeRight: style === "picture" ? width * 0.14 : width * 0.07
    readonly property real writeBottom: style === "picture" ? height * 0.16 : lineGap * 0.5
    readonly property real ratio: style === "picture"
                                  ? (picture.implicitWidth > 0 ? picture.implicitHeight / picture.implicitWidth : 0.8)
                                  : 0.82

    readonly property color sheet: style === "spiral" ? "#f7e6b2"
                                 : style === "kraft" ? "#dcc5a0"
                                 : style === "grid" ? "#fcfcf9" : "#fbf6ea"
    readonly property color rule: style === "kraft" ? Qt.rgba(0.48, 0.36, 0.22, 0.28)
                                : style === "spiral" ? Qt.rgba(0.62, 0.5, 0.25, 0.3)
                                : Qt.rgba(0.42, 0.55, 0.7, 0.3)

    // Shadow, a little lower and to the right, like paper lying on paper.
    Rectangle {
        visible: paper.style !== "picture"
        x: 2; y: 3
        width: parent.width
        height: parent.height
        radius: back.radius
        color: Qt.rgba(0.2, 0.15, 0.1, 0.16)
    }

    Rectangle {
        id: back
        visible: paper.style !== "picture"
        anchors.fill: parent
        radius: paper.style === "spiral" ? paper.width * 0.035 : 1.5
        color: paper.sheet
        clip: true

        // Ruled lines, or a grid.
        Repeater {
            model: paper.style === "grid" ? 0 : Math.max(0, Math.floor((paper.height - paper.lineGap * 1.5) / paper.lineGap))
            Rectangle {
                x: paper.width * 0.03
                width: paper.width * 0.94
                y: paper.lineGap * 1.5 + index * paper.lineGap + paper.lineGap - 1
                height: 1
                color: paper.rule
            }
        }
        Repeater {
            model: paper.style === "grid" ? 14 : 0
            Rectangle {
                x: index * paper.width / 14
                width: 1
                height: paper.height
                color: Qt.rgba(0.45, 0.55, 0.7, 0.18)
            }
        }
        Repeater {
            model: paper.style === "grid" && paper.width > 0 ? Math.ceil(paper.height * 14 / paper.width) : 0
            Rectangle {
                y: index * paper.width / 14
                height: 1
                width: paper.width
                color: Qt.rgba(0.45, 0.55, 0.7, 0.18)
            }
        }
        // Margin line on ruled paper.
        Rectangle {
            visible: paper.style === "lined"
            x: paper.width * 0.13
            width: 1
            height: paper.height
            color: Qt.rgba(0.82, 0.35, 0.35, 0.45)
        }
        // Torn bottom edge on kraft.
        Rectangle {
            visible: paper.style === "kraft"
            anchors.bottom: parent.bottom
            width: parent.width
            height: paper.height * 0.03
            color: Qt.rgba(0.4, 0.28, 0.15, 0.12)
        }
    }

    // Spiral: punched holes with the wire coming round the edge.
    Repeater {
        model: paper.style === "spiral" ? 5 : 0
        Item {
            x: paper.width * 0.02
            y: paper.height * (0.14 + index * 0.18)
            width: paper.width * 0.09
            height: width
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * 0.42
                height: width
                radius: width / 2
                color: Qt.rgba(0.3, 0.24, 0.12, 0.35)
            }
            Rectangle {
                x: -parent.width * 0.35
                y: parent.height * 0.15
                width: parent.width * 0.85
                height: parent.height * 0.5
                radius: height / 2
                color: "transparent"
                border.color: "#b48b3c"
                border.width: Math.max(1, paper.width * 0.012)
            }
        }
    }

    Image {
        id: picture
        visible: paper.style === "picture"
        anchors.fill: parent
        source: paper.style === "picture" ? paper.imageSource : ""
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        smooth: true
        mipmap: true
    }

    // What holds the card. Drawn above the paper, partly over its edge.
    Item {
        id: holder
        anchors.horizontalCenter: parent.horizontalCenter
        y: -paper.width * 0.06
        width: paper.width
        height: paper.width * 0.2

        // Push pin: a round head with a light catch.
        Item {
            visible: paper.deco === "pin"
            x: parent.width * 0.47
            y: parent.height * 0.05
            width: paper.width * 0.1
            height: width
            Rectangle {
                x: 1.5; y: 2
                width: parent.width; height: width; radius: width / 2
                color: Qt.rgba(0, 0, 0, 0.18)
            }
            Rectangle {
                width: parent.width; height: width; radius: width / 2
                gradient: Gradient {
                    GradientStop { position: 0; color: "#e05a50" }
                    GradientStop { position: 1; color: "#9a2a24" }
                }
            }
            Rectangle {
                x: parent.width * 0.22; y: parent.width * 0.18
                width: parent.width * 0.28; height: width; radius: width / 2
                color: Qt.rgba(1, 1, 1, 0.55)
            }
        }

        // Binder clip: a brass jaw with a wire handle.
        Item {
            visible: paper.deco === "clip"
            anchors.horizontalCenter: parent.horizontalCenter
            width: paper.width * 0.36
            height: parent.height
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 0
                width: parent.width * 0.55
                height: parent.height * 0.55
                radius: width * 0.2
                color: "transparent"
                border.color: "#8d6c26"
                border.width: Math.max(1.2, paper.width * 0.014)
            }
            Rectangle {
                y: parent.height * 0.42
                width: parent.width
                height: parent.height * 0.42
                radius: Math.max(2, height * 0.18)
                gradient: Gradient {
                    GradientStop { position: 0; color: "#e6c46d" }
                    GradientStop { position: 0.55; color: "#c49a3e" }
                    GradientStop { position: 1; color: "#9c7528" }
                }
            }
        }

        // Washi tape, a little crooked.
        Rectangle {
            visible: paper.deco === "tape"
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.2
            width: paper.width * 0.34
            height: paper.width * 0.1
            rotation: -5
            color: Qt.rgba(0.93, 0.74, 0.74, 0.72)
            Rectangle {
                anchors.fill: parent
                anchors.margins: parent.height * 0.25
                color: "transparent"
                border.color: Qt.rgba(1, 1, 1, 0.45)
                border.width: 1
            }
        }

        // Two denim stars.
        Text {
            visible: paper.deco === "star"
            x: parent.width * 0.72
            y: -parent.height * 0.05
            text: "★"
            color: "#3d5a86"
            font.pixelSize: paper.width * 0.22
            rotation: 14
            style: Text.Raised
            styleColor: Qt.rgba(0, 0, 0, 0.2)
        }
        Text {
            visible: paper.deco === "star"
            x: parent.width * 0.04
            y: paper.height * 0.72
            text: "★"
            color: "#7b8aa3"
            font.pixelSize: paper.width * 0.13
            rotation: -18
        }

        Text {
            visible: paper.deco === "bow"
            x: parent.width * 0.04
            y: -parent.height * 0.1
            text: "🎀"
            font.family: ui.emoji
            font.pixelSize: paper.width * 0.24
            rotation: -12
        }
    }
}
