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
    readonly property bool singleCover: width < 760
    property int mobileCoverTab: 0 // 0 = Cover & design, 1 = This year questions

    // 0 = closed, 1 = open.
    property real progress: 0

    readonly property var yearPattern: /^(202[6-9]|20[3-9][0-9]|2[1-9][0-9]{2}|[3-9][0-9]{3})$/

    readonly property var coverDesigns: [
        { id: "classic",          title: qsTr("Classic Burgundy"), image: "",                                 trim: ui.cloth },
        { id: "ataturk-portrait", title: qsTr("Atatürk Portrait"), image: "qrc:/covers/ataturk-portrait.jpg", trim: "#1f1916" },
        { id: "ay-yildiz",        title: qsTr("Crescent & Star"),  image: "qrc:/covers/ay-yildiz.jpg",        trim: "#460e16" },
        { id: "almond-blossom",   title: qsTr("Almond Blossom"),   image: "qrc:/covers/almond-blossom.jpg",   trim: "#2d424b" },
        { id: "burgundy-plaid",   title: qsTr("Burgundy Plaid"),   image: "qrc:/covers/burgundy-plaid.jpg",   trim: "#4d171c" },
        { id: "ataturk-kocatepe", title: qsTr("Atatürk Kocatepe"), image: "qrc:/covers/ataturk-kocatepe.jpg", trim: "#1c2a35" }
    ]
    readonly property var activeCover: {
        for (let i = 0; i < coverDesigns.length; ++i)
            if (coverDesigns[i].id === backend.coverDesign)
                return coverDesigns[i]
        return coverDesigns[0]
    }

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
        previewReopen.stop()
        if (progress < 1)
            openAnim.restart()
    }

    function previewClosedCover() {
        autoOpen.stop()
        openAnim.stop()
        closeAnim.duration = 650
        closeAnim.restart()
        previewReopen.restart()
    }

    NumberAnimation {
        id: openAnim
        target: cover
        property: "progress"
        to: 1
        duration: 1100
        easing.type: Easing.InOutCubic
    }
    NumberAnimation {
        id: closeAnim
        target: cover
        property: "progress"
        to: 0
        duration: 0
        easing.type: Easing.InOutCubic
    }
    Timer {
        id: previewReopen
        interval: 2200
        onTriggered: cover.openCover()
    }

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
        visible: !cover.singleCover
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

            // Outside: cloth or custom cover artwork, spine hinge, elastic band.
            Rectangle {
                id: front
                anchors.fill: parent
                visible: cover.progress < 0.5
                radius: 6
                color: cover.activeCover.trim
                clip: true

                TapHandler { onTapped: cover.openCover() }
                HoverHandler { cursorShape: Qt.PointingHandCursor }

                Image {
                    anchors.fill: parent
                    visible: cover.activeCover.image !== ""
                    source: cover.activeCover.image
                    fillMode: Image.PreserveAspectCrop
                    smooth: true
                    mipmap: true
                }

                Canvas {
                    anchors.fill: parent
                    visible: cover.activeCover.image === ""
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
                        GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.38) }
                        GradientStop { position: 0.7; color: Qt.rgba(0, 0, 0, 0.08) }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }
                Rectangle { x: 26; width: 1; height: parent.height; color: Qt.rgba(0, 0, 0, 0.25) }
                // Blind-debossed frame (classic cover only).
                Rectangle {
                    visible: cover.activeCover.image === ""
                    anchors.fill: parent
                    anchors.margins: 36
                    anchors.leftMargin: 50
                    color: "transparent"
                    radius: 2
                    border.color: Qt.alpha(ui.foil, 0.32)
                }
                Image {
                    id: emblem
                    visible: cover.activeCover.image === ""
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
                    visible: cover.activeCover.image === ""
                    anchors.horizontalCenter: emblem.horizontalCenter
                    y: emblem.y + emblem.height * 0.9
                    text: backend.coverYear
                    color: ui.foil
                    font.family: ui.display
                    font.pixelSize: 40
                    font.letterSpacing: 6
                }
                Rectangle {
                    visible: cover.activeCover.image === ""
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
                    opacity: cover.activeCover.image === "" ? 1.0 : 0.72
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
                color: cover.activeCover.trim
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

                        // Cover selector: pick any bundled cover and preview it closed.
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: qsTr("Cover design")
                                    color: win.inkSoft
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                }
                                Item { Layout.fillWidth: true }
                                AbstractButton {
                                    id: previewBtn
                                    implicitWidth: previewLbl.implicitWidth + 14
                                    implicitHeight: 22
                                    hoverEnabled: true
                                    focusPolicy: Qt.NoFocus
                                    onClicked: cover.previewClosedCover()
                                    background: Rectangle {
                                        radius: 11
                                        color: previewBtn.hovered ? Qt.alpha(win.ink, 0.1) : "transparent"
                                        border.color: win.rule
                                    }
                                    contentItem: Text {
                                        id: previewLbl
                                        text: qsTr("Preview cover")
                                        color: win.inkSoft
                                        font.pixelSize: 11
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                    }
                                }
                            }

                            Row {
                                Layout.alignment: Qt.AlignHCenter
                                spacing: 10
                                Repeater {
                                    model: cover.coverDesigns
                                    delegate: AbstractButton {
                                        id: coverThumb
                                        required property var modelData
                                        readonly property bool selected: backend.coverDesign === modelData.id
                                        width: 52
                                        height: 74
                                        hoverEnabled: true
                                        focusPolicy: Qt.NoFocus
                                        onClicked: {
                                            backend.setCoverField("coverDesign", modelData.id)
                                            cover.previewClosedCover()
                                        }
                                        ToolTip.visible: hovered
                                        ToolTip.delay: 350
                                        ToolTip.text: modelData.title
                                        background: Rectangle {
                                            radius: 5
                                            color: coverThumb.modelData.trim
                                            border.width: coverThumb.selected ? 2.5 : 1
                                            border.color: coverThumb.selected ? theme.accent
                                                        : coverThumb.hovered ? win.ink : win.rule
                                            clip: true

                                            Image {
                                                anchors.fill: parent
                                                anchors.margins: coverThumb.selected ? 2 : 1
                                                visible: coverThumb.modelData.image !== ""
                                                source: coverThumb.modelData.image
                                                sourceSize: Qt.size(120, 170)
                                                fillMode: Image.PreserveAspectCrop
                                                smooth: true
                                                mipmap: true
                                            }
                                            Image {
                                                anchors.centerIn: parent
                                                visible: coverThumb.modelData.image === ""
                                                width: 28
                                                height: 28
                                                source: "qrc:/icons/emblem.png"
                                                sourceSize: Qt.size(64, 64)
                                                fillMode: Image.PreserveAspectFit
                                                smooth: true
                                            }
                                        }
                                        scale: hovered ? 1.06 : 1.0
                                        Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutBack } }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ── Single-page mobile & portrait-tablet cover view ────────────────
    Item {
        id: mobileCover
        objectName: "mobileCover"
        visible: cover.singleCover
        anchors.fill: parent
        anchors.margins: win.phone ? 8 : 20

        ColumnLayout {
            anchors.fill: parent
            spacing: 10

            // Switch between Cover/Design and This Year questions on compact screens.
            Row {
                Layout.alignment: Qt.AlignHCenter
                spacing: 6
                Repeater {
                    model: [qsTr("Cover"), qsTr("This year")]
                    delegate: AbstractButton {
                        id: mcTab
                        implicitWidth: mcLbl.implicitWidth + 28
                        implicitHeight: 32
                        checked: cover.mobileCoverTab === index
                        onClicked: cover.mobileCoverTab = index
                        background: Rectangle {
                            radius: 16
                            color: mcTab.checked ? Qt.alpha(theme.accent, 0.22) : ui.raised
                            border.color: mcTab.checked ? theme.accent : ui.border
                        }
                        contentItem: Text {
                            id: mcLbl
                            text: modelData
                            color: mcTab.checked ? ui.text : ui.textMuted
                            font.pixelSize: 13
                            font.weight: mcTab.checked ? Font.DemiBold : Font.Normal
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                }
            }

            // Tab 0: Identity, Year, Cover preview & picker.
            PaperFill {
                visible: cover.mobileCoverTab === 0
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.maximumWidth: 520
                Layout.alignment: Qt.AlignHCenter
                radius: 12

                ScrollView {
                    anchors.fill: parent
                    anchors.margins: 18
                    clip: true
                    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                    contentWidth: availableWidth

                    ColumnLayout {
                        width: parent.width
                        spacing: 14

                        // Compact preview of the selected cover art.
                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 132
                            Layout.preferredHeight: 186
                            radius: 8
                            color: cover.activeCover.trim
                            clip: true
                            border.color: win.rule

                            Image {
                                anchors.fill: parent
                                visible: cover.activeCover.image !== ""
                                source: cover.activeCover.image
                                fillMode: Image.PreserveAspectCrop
                                smooth: true
                                mipmap: true
                            }
                            Image {
                                anchors.centerIn: parent
                                visible: cover.activeCover.image === ""
                                width: 64
                                height: 64
                                source: "qrc:/icons/emblem.png"
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                            }
                        }

                        // Owner name
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            Text {
                                text: qsTr("This planner belongs to")
                                color: win.inkSoft
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                            }
                            TextInput {
                                Layout.fillWidth: true
                                text: backend.coverOwner
                                color: win.ink
                                font.family: ui.display
                                font.italic: true
                                font.pixelSize: 22
                                maximumLength: 30
                                selectByMouse: true
                                onTextChanged: if (text !== backend.coverOwner) backend.setCoverField("coverOwner", text)
                            }
                            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: win.rule }
                        }

                        YearPicker {
                            Layout.alignment: Qt.AlignHCenter
                        }

                        // Touch-friendly horizontal cover design strip
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Text {
                                text: qsTr("Cover design")
                                color: win.inkSoft
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                            }
                            Flickable {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 80
                                contentWidth: mobCoversRow.implicitWidth
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds
                                Row {
                                    id: mobCoversRow
                                    spacing: 10
                                    Repeater {
                                        model: cover.coverDesigns
                                        delegate: AbstractButton {
                                            required property var modelData
                                            readonly property bool selected: backend.coverDesign === modelData.id
                                            width: 54
                                            height: 76
                                            onClicked: backend.setCoverField("coverDesign", modelData.id)
                                            background: Rectangle {
                                                radius: 6
                                                color: modelData.trim
                                                border.width: selected ? 2.5 : 1
                                                border.color: selected ? theme.accent : win.rule
                                                clip: true
                                                Image {
                                                    anchors.fill: parent
                                                    anchors.margins: selected ? 2 : 1
                                                    visible: modelData.image !== ""
                                                    source: modelData.image
                                                    sourceSize: Qt.size(120, 170)
                                                    fillMode: Image.PreserveAspectCrop
                                                    smooth: true
                                                }
                                                Image {
                                                    anchors.centerIn: parent
                                                    visible: modelData.image === ""
                                                    width: 28
                                                    height: 28
                                                    source: "qrc:/icons/emblem.png"
                                                    fillMode: Image.PreserveAspectFit
                                                    smooth: true
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Tab 1: This year reflection questions.
            PaperFill {
                visible: cover.mobileCoverTab === 1
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.maximumWidth: 520
                Layout.alignment: Qt.AlignHCenter
                radius: 12

                ScrollView {
                    anchors.fill: parent
                    anchors.margins: 18
                    clip: true
                    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                    contentWidth: availableWidth

                    ColumnLayout {
                        width: parent.width
                        spacing: 14

                        Text {
                            text: qsTr("This year")
                            color: win.ink
                            font.family: ui.display
                            font.pixelSize: 26
                            font.weight: Font.Bold
                        }

                        Repeater {
                            model: [
                                { key: "coverTheme", label: qsTr("What is my purpose in life, what do I want?") },
                                { key: "coverIntention", label: qsTr("What is your biggest goal this year?") },
                                { key: "coverNote", label: qsTr("Note to myself") }
                            ]
                            delegate: ColumnLayout {
                                Layout.fillWidth: true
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
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: Math.max(32, contentHeight + 8)
                                    text: backend[modelData.key]
                                    color: win.textColor
                                    font.family: win.textFont
                                    font.pixelSize: 16
                                    wrapMode: TextEdit.Wrap
                                    selectByMouse: true
                                    onTextChanged: if (text !== backend[modelData.key]) backend.setCoverField(modelData.key, text)
                                }
                                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: win.rule }
                            }
                        }
                    }
                }
            }

            // Bottom action buttons on single-page cover
            RowLayout {
                Layout.fillWidth: true
                Layout.maximumWidth: 520
                Layout.alignment: Qt.AlignHCenter
                spacing: 10

                AbstractButton {
                    Layout.preferredHeight: 42
                    Layout.preferredWidth: mobDaysLbl.implicitWidth + 24
                    onClicked: backend.openNotebook()
                    background: Rectangle { radius: 21; color: ui.raised; border.color: ui.border }
                    contentItem: Text {
                        id: mobDaysLbl
                        text: qsTr("Go to days")
                        color: ui.text
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }

                AbstractButton {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 42
                    onClicked: backend.openFrontSection("yearly", 0)
                    background: Rectangle { radius: 21; color: theme.accent }
                    contentItem: Text {
                        text: qsTr("Open the planner")
                        color: theme.accentForeground
                        font.pixelSize: 14
                        font.weight: Font.DemiBold
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }
        }
    }
}
