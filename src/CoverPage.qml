import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// The planner as it first appears: a closed burgundy hardcover that swings
// open. Inside the cover sit the owner's name and the year; the first page
// keeps the year's questions. "Open the planner" turns to the days.
//
// The book is laid out at one canonical size and scaled to the window, so it
// keeps its proportions from a split screen to a wide monitor.
Item {
    id: cover
    objectName: "coverPage"
    clip: true

    readonly property real pageW: 480
    readonly property real pageH: 680
    readonly property real fit: Math.min((width - 64) / (pageW * 2), (height - 56) / pageH, 1.25)

    // 0 = closed, 1 = open.
    property real progress: 0

    readonly property var yearPattern: /^(202[6-9]|20[3-9][0-9]|2[1-9][0-9]{2}|[3-9][0-9]{3})$/

    // 0 = first page lying on the right, 1 = turned over onto the left.
    property real turn: 0
    property string turnTarget: "yearly" // "yearly" (first page after cover) or "daily"
    readonly property bool turning: turnAnim.running

    // "Open the planner" / next page: turns the first page over to the
    // Yearly Log sitting right after the cover.
    function turnToPlanner(targetSection) {
        if (turnAnim.running)
            return
        turnTarget = targetSection || "yearly"
        autoOpen.stop()
        openAnim.stop()
        progress = 1
        turn = 0
        turnAnim.restart()
    }

    NumberAnimation {
        id: turnAnim
        target: cover
        property: "turn"
        from: 0
        to: 1
        duration: 700
        easing.type: Easing.InOutSine
        onFinished: {
            if (cover.turnTarget === "habits")
                backend.openFrontSection("habits", 0)
            else if (cover.turnTarget === "yearly")
                backend.openFrontSection("yearly", 0)
            else
                backend.openNotebook()
        }
    }

    function openCover() {
        closeAnim.stop()
        if (progress < 1)
            openAnim.restart()
    }

    NumberAnimation {
        id: openAnim
        target: cover
        property: "progress"
        to: 1
        duration: 1100
        easing.type: Easing.InOutCubic
    }
    NumberAnimation { id: closeAnim; target: cover; property: "progress"; to: 0; duration: 0 }

    // Each time the cover is shown it starts shut, then opens by itself.
    Timer {
        id: autoOpen
        interval: 450
        onTriggered: cover.openCover()
    }
    // Coming back to the cover starts it shut again, then it opens by itself.
    // (Not tied to visibility: the cover stays visible while it fades out.)
    Connections {
        target: backend
        function onCoverModeChanged() {
            if (backend.coverMode) {
                cover.turn = 0
                cover.progress = 0
                autoOpen.restart()
            }
        }
    }
    Component.onCompleted: if (visible) autoOpen.restart()

    component Lift: Repeater {
        property Item target
        property bool shown: true
        model: 4
        delegate: Rectangle {
            visible: shown
            x: target.x - index * 2
            y: target.y + 3 + index * 2
            width: target.width + index * 4
            height: target.height + index * 2
            radius: 6 + index * 2
            color: "#000000"
            opacity: 0.22 / (index + 1)
        }
    }

    component PaperFill: Rectangle {
        radius: 6
        border.color: win.pageBorder
        gradient: Gradient {
            GradientStop { position: 0.0; color: win.pageTop }
            GradientStop { position: 1.0; color: win.pageBottom }
        }
    }

    Item {
        id: book
        width: cover.pageW * 2
        height: cover.pageH
        anchors.centerIn: parent
        scale: cover.fit
        // Closed, the cover sits in the middle; opening slides the spread
        // so both pages are centred.
        transform: Translate { x: -cover.pageW / 2 * (1 - cover.progress) * cover.fit }

        // ── First page (right) ─────────────────────────────────────────
        Lift { target: firstPage }
        // The page under it, blank and ruled, seen as the first one turns.
        PaperFill {
            x: cover.pageW
            width: cover.pageW
            height: cover.pageH
            visible: cover.turn > 0
            Column {
                anchors.fill: parent
                anchors.margins: 40
                anchors.topMargin: 110
                spacing: 30
                Repeater {
                    model: 17
                    Rectangle { width: parent.width; height: 1; color: win.rule }
                }
            }
        }
        PaperFill {
            id: firstPage
            x: cover.pageW
            width: cover.pageW
            height: cover.pageH

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 40
                spacing: 0

                Text {
                    text: qsTr("This year")
                    color: win.ink
                    font.family: ui.display
                    font.pixelSize: 32
                    font.weight: Font.Bold
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.topMargin: 14
                    Layout.bottomMargin: 6
                    Layout.preferredHeight: 1
                    color: win.rule
                }

                Repeater {
                    model: [
                        { key: "coverTheme", label: qsTr("What is my purpose in life, what do I want?") },
                        { key: "coverIntention", label: qsTr("What is your biggest goal this year?") },
                        { key: "coverNote", label: qsTr("Note to myself") }
                    ]
                    delegate: ColumnLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 20
                        spacing: 6
                        Text {
                            Layout.fillWidth: true
                            text: modelData.label
                            color: win.inkSoft
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                            wrapMode: Text.WordWrap
                        }
                        TextEdit {
                            id: answer
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.max(28, contentHeight + 6)
                            text: backend[modelData.key]
                            color: win.textColor
                            selectionColor: theme.accent
                            selectedTextColor: theme.accentForeground
                            font.family: win.textFont
                            font.pixelSize: 17
                            wrapMode: TextEdit.Wrap
                            selectByMouse: true
                            onTextChanged: {
                                if (text !== backend[modelData.key])
                                    backend.setCoverField(modelData.key, text)
                            }
                            Text {
                                anchors.fill: parent
                                visible: answer.text.length === 0 && !answer.activeFocus
                                text: qsTr("Write here")
                                color: win.inkSoft
                                font: answer.font
                            }
                            Connections {
                                target: backend
                                function onCoverChanged() {
                                    if (answer.text !== backend[modelData.key])
                                        answer.text = backend[modelData.key]
                                }
                            }
                        }
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: answer.activeFocus ? win.inkSoft : win.rule
                        }
                    }
                }

                Item { Layout.fillHeight: true }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    AbstractButton {
                        id: goTodayButton
                        implicitWidth: goTodayText.implicitWidth + 24
                        implicitHeight: 40
                        hoverEnabled: true
                        onClicked: cover.turnToPlanner("daily")
                        background: Rectangle {
                            radius: 20
                            color: goTodayButton.hovered ? Qt.alpha(win.ink, 0.1) : "transparent"
                            border.color: win.rule
                        }
                        contentItem: Text {
                            id: goTodayText
                            text: qsTr("Go to days")
                            color: win.inkSoft
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                    }

                    Item { Layout.fillWidth: true }

                    AbstractButton {
                        id: openButton
                        objectName: "openPlanner"
                        implicitWidth: openRow.implicitWidth + 40
                        implicitHeight: 46
                        hoverEnabled: true
                        onClicked: cover.turnToPlanner("yearly")
                        background: Rectangle {
                            radius: 23
                            color: openButton.hovered ? Qt.alpha(win.ink, 0.9) : win.ink
                        }
                        contentItem: Item {
                            Row {
                                id: openRow
                                anchors.centerIn: parent
                                spacing: 8
                                Text {
                                    text: qsTr("Open the planner")
                                    color: win.paper
                                    font.pixelSize: 15
                                    font.weight: Font.DemiBold
                                }
                                Icon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: "chevron-right"
                                    size: 16
                                    stroke: 2.4
                                    color: win.paper
                                }
                            }
                        }
                    }
                }
            }
        }

        // The first page while it turns, drawn by the page-turn shader.
        ShaderEffectSource {
            id: firstPageTexture
            sourceItem: cover.turn > 0 ? firstPage : null
            hideSource: true
            visible: false
        }
        ShaderEffect {
            x: firstPage.x
            y: firstPage.y
            z: 3
            width: firstPage.width
            height: firstPage.height
            visible: cover.turn > 0
            property variant front: firstPageTexture
            property variant back: firstPageTexture
            property real progress: cover.turn
            property real mirror: 0
            property real pageW: width
            property real pageH: height
            property real eyeX: 0
            property real eyeY: height / 2
            property real depth: Math.max(2600, width * 4.2)
            property real hasBack: 0
            property real fade: 1
            property real topLead: 0
            property color backColor: win.paper
            mesh: GridMesh { resolution: Qt.size(24, 40) }
            blending: true
            vertexShader: "qrc:/shaders/pageturn.vert.qsb"
            fragmentShader: "qrc:/shaders/pageturn.frag.qsb"
        }

        // ── The board: front cover, and the inside of the cover ────────
        Lift { target: board; shown: cover.progress < 0.02 }
        Item {
            id: board
            x: cover.pageW
            width: cover.pageW
            height: cover.pageH
            z: 2
            transform: Rotation {
                origin.x: 0
                origin.y: cover.pageH / 2
                axis { x: 0; y: 1; z: 0 }
                angle: -180 * cover.progress
            }

            // Outside: cloth, foil mark, year and name plate.
            Rectangle {
                id: front
                anchors.fill: parent
                visible: cover.progress < 0.5
                radius: 6
                color: ui.cloth

                TapHandler { onTapped: cover.openCover() }
                HoverHandler { cursorShape: Qt.PointingHandCursor }

                Canvas {
                    anchors.fill: parent
                    onPaint: {
                        const ctx = getContext("2d")
                        ctx.clearRect(0, 0, width, height)
                        ctx.lineWidth = 1
                        ctx.strokeStyle = "rgba(255,255,255,0.025)"
                        for (let y = 0.5; y < height; y += 3) {
                            ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(width, y); ctx.stroke()
                        }
                        ctx.strokeStyle = "rgba(0,0,0,0.05)"
                        for (let x = 0.5; x < width; x += 3) {
                            ctx.beginPath(); ctx.moveTo(x, 0); ctx.lineTo(x, height); ctx.stroke()
                        }
                    }
                    Component.onCompleted: requestPaint()
                }
                // Hinge where the board bends.
                Rectangle {
                    width: 26
                    height: parent.height
                    radius: parent.radius
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.35) }
                        GradientStop { position: 0.7; color: Qt.rgba(0, 0, 0, 0.08) }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }
                Rectangle { x: 26; width: 1; height: parent.height; color: Qt.rgba(0, 0, 0, 0.25) }
                // Blind-debossed frame.
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 36
                    anchors.leftMargin: 50
                    color: "transparent"
                    radius: 2
                    border.color: Qt.alpha(ui.foil, 0.32)
                }
                Image {
                    id: emblem
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.horizontalCenterOffset: 7
                    y: 130
                    width: 250
                    height: 250
                    source: "qrc:/icons/emblem.png"
                    sourceSize: Qt.size(520, 520)
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    mipmap: true
                }
                Text {
                    anchors.horizontalCenter: emblem.horizontalCenter
                    y: emblem.y + emblem.height * 0.9
                    text: backend.coverYear
                    color: ui.foil
                    font.family: ui.display
                    font.pixelSize: 40
                    font.letterSpacing: 6
                }
                Rectangle {
                    anchors.horizontalCenter: emblem.horizontalCenter
                    y: 540
                    width: 270
                    height: 52
                    radius: 2
                    color: Qt.darker(ui.cloth, 1.18)
                    border.color: Qt.alpha(ui.foil, 0.55)
                    Text {
                        anchors.fill: parent
                        anchors.margins: 10
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: backend.coverOwner
                        color: ui.foil
                        font.family: ui.display
                        font.italic: true
                        font.pixelSize: 21
                        elide: Text.ElideRight
                    }
                }
                // The elastic band that keeps the book shut.
                Rectangle {
                    anchors.right: parent.right
                    anchors.rightMargin: 44
                    width: 14
                    height: parent.height
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "#1c0a10" }
                        GradientStop { position: 0.45; color: "#3a141f" }
                        GradientStop { position: 1.0; color: "#1c0a10" }
                    }
                }
            }

            // Inside: cloth turn-ins around the endpaper, mirrored back so
            // it reads correctly once the board has swung over.
            Rectangle {
                id: inside
                anchors.fill: parent
                visible: cover.progress >= 0.5
                radius: 6
                color: ui.cloth
                transform: Scale { origin.x: cover.pageW / 2; xScale: -1 }

                PaperFill {
                    anchors.fill: parent
                    anchors.margins: 16
                    anchors.rightMargin: 8
                    radius: 2

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 32
                        spacing: 0

                        Text {
                            text: qsTr("This planner belongs to")
                            color: win.inkSoft
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                        }
                        TextInput {
                            id: ownerInput
                            objectName: "coverOwner"
                            Layout.fillWidth: true
                            Layout.topMargin: 10
                            text: backend.coverOwner
                            color: win.ink
                            selectionColor: theme.accent
                            selectedTextColor: theme.accentForeground
                            font.family: ui.display
                            font.italic: true
                            font.pixelSize: 26
                            maximumLength: 30
                            selectByMouse: true
                            clip: true
                            onTextChanged: {
                                if (text !== backend.coverOwner)
                                    backend.setCoverField("coverOwner", text)
                            }
                            Text {
                                anchors.fill: parent
                                visible: ownerInput.text.length === 0 && !ownerInput.activeFocus
                                text: qsTr("Your name")
                                color: win.inkSoft
                                font: ownerInput.font
                            }
                            Connections {
                                target: backend
                                function onCoverChanged() {
                                    if (ownerInput.text !== backend.coverOwner)
                                        ownerInput.text = backend.coverOwner
                                }
                            }
                        }
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.topMargin: 6
                            Layout.preferredHeight: 1
                            color: ownerInput.activeFocus ? win.inkSoft : win.rule
                        }

                        // The year sits in the middle of the page, as on a
                        // printed planner's title page.
                        Item { Layout.fillHeight: true }
                        YearPicker {
                            Layout.alignment: Qt.AlignHCenter
                        }
                        Item { Layout.fillHeight: true }

                        Image {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 120
                            Layout.preferredHeight: 120
                            source: "qrc:/icons/emblem.png"
                            sourceSize: Qt.size(240, 240)
                            fillMode: Image.PreserveAspectFit
                            opacity: win.darkPage ? 0.5 : 0.75
                            smooth: true
                            mipmap: true
                        }
                    }
                }
            }
        }
    }
}
