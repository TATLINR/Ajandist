import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs

// Stickers: emoji to click onto the page, the user's own cut-out stickers,
// and note cards to write on.
Popup {
    id: popup
    objectName: "stickerPopup"
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent
    padding: 10
    width: Math.min(340, win.width - 24)

    property int tab: 0
    property string activePack: "all"

    readonly property var stickerPacks: [
        { id: "flowers",   title: qsTr("Flowers") },
        { id: "friends",   title: qsTr("Pofuduk and friends") },
        { id: "turkiye",   title: qsTr("Türkiye") },
        { id: "winter",    title: qsTr("Winter & Holiday") },
        { id: "midnight",  title: qsTr("Midnight Blue") },
        { id: "lavender",  title: qsTr("Lavender Vintage") },
        { id: "lace",      title: qsTr("Lace Tapes") },
        { id: "mood",      title: qsTr("Mood & Humor") },
        { id: "cats",      title: qsTr("Cats") },
        { id: "cozy",      title: qsTr("Cozy & Daily") },
        { id: "botanical", title: qsTr("Botanical") },
        { id: "autumn",    title: qsTr("Autumn") }
    ]

    component PackTitle: Text {
        topPadding: 4
        color: ui.textMuted
        font.pixelSize: 11
        font.weight: Font.DemiBold
    }

    readonly property var stickers: [
        "⭐", "❤️", "✅", "🎉", "📌", "💡",
        "🔥", "🌱", "🌸", "☕", "📚", "🎯",
        "🏃", "🎵", "✈️", "🎂", "☀️", "🌙",
        "⚡", "🍀", "💪", "😊", "🙏", "🏆"
    ]
    readonly property var notePresets: [
        { style: "lined", deco: "pin" },
        { style: "spiral", deco: "none" },
        { style: "kraft", deco: "clip" },
        { style: "grid", deco: "tape" },
        { style: "lined", deco: "star" },
        { style: "kraft", deco: "bow" }
    ]

    background: Rectangle {
        radius: ui.radius
        color: ui.overlay
        border.color: ui.borderStrong
    }

    FileDialog {
        id: sheetDialog
        title: qsTr("Add a sticker sheet")
        nameFilters: [qsTr("Pictures (*.png *.jpg *.jpeg *.webp *.bmp)")]
        onAccepted: {
            if (backend.importStickerSheet(selectedFile) > 0)
                popup.tab = 1
        }
    }

    contentItem: Column {
        spacing: 10

        Row {
            spacing: 2
            Repeater {
                model: [qsTr("Emoji"), qsTr("Stickers"), qsTr("Note cards")]
                delegate: AbstractButton {
                    id: tabButton
                    objectName: "stickerTab" + index
                    height: 28
                    width: tabLabel.implicitWidth + 20
                    hoverEnabled: true
                    focusPolicy: Qt.NoFocus
                    checked: popup.tab === index
                    onClicked: popup.tab = index
                    background: Rectangle {
                        radius: ui.radiusSm
                        color: tabButton.checked ? Qt.alpha(theme.accent, 0.18)
                             : tabButton.hovered ? ui.hover : "transparent"
                    }
                    contentItem: Text {
                        id: tabLabel
                        text: modelData
                        color: tabButton.checked ? ui.text : ui.textMuted
                        font.pixelSize: 12
                        font.weight: tabButton.checked ? Font.DemiBold : Font.Normal
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }
        }

        // Emoji.
        Grid {
            visible: popup.tab === 0
            columns: 6
            spacing: 2
            Repeater {
                model: popup.stickers
                delegate: AbstractButton {
                    id: emojiButton
                    width: 48
                    height: 44
                    hoverEnabled: true
                    onClicked: {
                        win.startDrawing(false)
                        win.stickerGlyph = modelData
                        popup.close()
                    }
                    background: Rectangle {
                        radius: ui.radiusSm
                        color: emojiButton.hovered ? ui.hover : "transparent"
                    }
                    contentItem: Text {
                        text: modelData
                        font.family: ui.emoji
                        font.pixelSize: 22
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        scale: emojiButton.hovered ? 1.18 : 1
                        Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutBack } }
                    }
                }
            }
        }

        // Pack filter strip for quick navigation across all sticker packs.
        Flickable {
            visible: popup.tab === 1
            width: popup.availableWidth
            height: 28
            contentWidth: packChips.implicitWidth
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Row {
                id: packChips
                spacing: 4
                Repeater {
                    model: [{ id: "all", title: qsTr("All") }].concat(popup.stickerPacks)
                    delegate: AbstractButton {
                        id: chip
                        required property var modelData
                        height: 24
                        width: chipText.implicitWidth + 14
                        hoverEnabled: true
                        focusPolicy: Qt.NoFocus
                        checked: popup.activePack === chip.modelData.id
                        onClicked: popup.activePack = chip.modelData.id
                        background: Rectangle {
                            radius: 12
                            color: chip.checked ? Qt.alpha(theme.accent, 0.22)
                                 : chip.hovered ? ui.hover : "transparent"
                            border.color: chip.checked ? theme.accent : ui.border
                        }
                        contentItem: Text {
                            id: chipText
                            text: chip.modelData.title
                            color: chip.checked ? ui.text : ui.textMuted
                            font.pixelSize: 11
                            font.weight: chip.checked ? Font.DemiBold : Font.Normal
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                }
            }
        }

        // Drawn sticker packs, then the user's own cut-out stickers.
        ScrollView {
            id: packs
            visible: popup.tab === 1
            width: popup.availableWidth
            height: 332
            clip: true
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
            contentWidth: availableWidth

            Column {
                width: packs.availableWidth
                spacing: 6

                Repeater {
                    model: popup.activePack === "all"
                           ? popup.stickerPacks
                           : popup.stickerPacks.filter(p => p.id === popup.activePack)
                    delegate: Column {
                        id: pack
                        required property var modelData
                        spacing: 4
                        PackTitle { text: pack.modelData.title }
                        Grid {
                            columns: 4
                            spacing: 2
                            Repeater {
                                model: backend.builtinStickers.filter(s => s.pack === pack.modelData.id)
                                delegate: AbstractButton {
                                    id: drawn
                                    objectName: "builtinSticker"
                                    required property var modelData
                                    width: (packs.availableWidth - 6) / 4
                                    height: width
                                    padding: 6
                                    hoverEnabled: true
                                    focusPolicy: Qt.NoFocus
                                    onClicked: {
                                        if (backend.placeBuiltinSticker(drawn.modelData.name))
                                            popup.close()
                                    }
                                    background: Rectangle {
                                        radius: ui.radiusSm
                                        color: drawn.hovered ? ui.hover : "transparent"
                                    }
                                    contentItem: Image {
                                        source: "qrc:/stickers/" + (drawn.modelData.file || (drawn.modelData.name + ".svg"))
                                        sourceSize: Qt.size(144, 144)
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                        smooth: true
                                        scale: drawn.hovered ? 1.08 : 1
                                        Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutBack } }
                                    }
                                }
                            }
                        }
                    }
                }

                PackTitle {
                    text: qsTr("My stickers")
                }
                Text {
                    visible: backend.stickerLibrary.length === 0
                    width: parent.width
                    text: qsTr("Add a picture of a sticker sheet. Each sticker on it is cut out on its own.")
                    color: ui.textFaint
                    font.pixelSize: 11
                    wrapMode: Text.Wrap
                }
                Grid {
                    columns: 6
                    spacing: 2
                    Repeater {
                        model: backend.stickerLibrary
                        delegate: AbstractButton {
                            id: tile
                            objectName: "libraryTile"
                            width: 48
                            height: 48
                            hoverEnabled: true
                            focusPolicy: Qt.NoFocus
                            onClicked: {
                                if (backend.placeLibrarySticker(modelData.file))
                                    popup.close()
                            }
                            ToolTip.visible: hovered && !noteButton.hovered && !dropButton.hovered
                            ToolTip.delay: 600
                            ToolTip.text: qsTr("Put on the page")
                            background: Rectangle {
                                radius: ui.radiusSm
                                color: tile.hovered ? ui.hover : "transparent"
                            }
                            contentItem: Image {
                                source: backend.libraryUrl + modelData.file
                                sourceSize: Qt.size(88, 88)
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                                smooth: true
                                scale: tile.hovered ? 1.1 : 1
                                Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutBack } }
                            }
                            AbstractButton {
                                id: noteButton
                                anchors.left: parent.left
                                anchors.bottom: parent.bottom
                                width: 18
                                height: 18
                                visible: tile.hovered
                                hoverEnabled: true
                                focusPolicy: Qt.NoFocus
                                onClicked: {
                                    if (backend.addNote("picture", "none", modelData.file))
                                        popup.close()
                                }
                                ToolTip.visible: hovered
                                ToolTip.text: qsTr("Put on the page to write on")
                                background: Rectangle {
                                    radius: 9
                                    color: noteButton.hovered ? theme.accent : "#2a2930"
                                    border.color: "#ffffff"
                                }
                                contentItem: Icon { name: "pen"; size: 10; stroke: 2.4; color: "#ffffff" }
                            }
                            AbstractButton {
                                id: dropButton
                                anchors.right: parent.right
                                anchors.top: parent.top
                                width: 18
                                height: 18
                                visible: tile.hovered
                                hoverEnabled: true
                                focusPolicy: Qt.NoFocus
                                onClicked: backend.removeLibrarySticker(modelData.file)
                                ToolTip.visible: hovered
                                ToolTip.text: qsTr("Delete from my stickers")
                                background: Rectangle {
                                    radius: 9
                                    color: dropButton.hovered ? ui.danger : "#2a2930"
                                    border.color: "#ffffff"
                                }
                                contentItem: Icon { name: "x"; size: 10; stroke: 3; color: "#ffffff" }
                            }
                        }
                    }
                }
                AbstractButton {
                    id: addSheet
                    objectName: "addStickerSheet"
                    width: parent.width
                    height: 32
                    hoverEnabled: true
                    focusPolicy: Qt.NoFocus
                    onClicked: sheetDialog.open()
                    background: Rectangle {
                        radius: ui.radiusSm
                        color: addSheet.hovered ? ui.hover : "transparent"
                        border.color: ui.border
                    }
                    contentItem: Row {
                        spacing: 6
                        leftPadding: 10
                        Icon { anchors.verticalCenter: parent.verticalCenter; name: "plus"; size: 14; color: ui.text }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: qsTr("Add a sticker sheet…")
                            color: ui.text
                            font.pixelSize: 12
                        }
                    }
                }
            }
        }

        // Note cards.
        Grid {
            visible: popup.tab === 2
            columns: 3
            columnSpacing: 6
            rowSpacing: 6
            Repeater {
                model: popup.notePresets
                delegate: AbstractButton {
                    id: preset
                    objectName: "notePreset"
                    width: (popup.availableWidth - 12) / 3
                    height: width * 0.9
                    hoverEnabled: true
                    focusPolicy: Qt.NoFocus
                    onClicked: {
                        if (backend.addNote(modelData.style, modelData.deco))
                            popup.close()
                    }
                    background: Rectangle {
                        radius: ui.radiusSm
                        color: preset.hovered ? ui.hover : "transparent"
                    }
                    contentItem: Item {
                        NotePaper {
                            anchors.centerIn: parent
                            anchors.verticalCenterOffset: 4
                            width: parent.width * 0.72
                            height: width * 0.82
                            style: modelData.style
                            deco: modelData.deco
                            rotation: index % 2 ? 3 : -3
                            scale: preset.hovered ? 1.06 : 1
                            Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutBack } }
                        }
                    }
                }
            }
        }

        Text {
            width: popup.availableWidth
            text: popup.tab === 2
                  ? qsTr("Click a card to write on it. Stickers can go on top.")
                  : qsTr("Click a sticker to select it: drag to move, pull a corner to resize, Delete removes it.")
            color: ui.textFaint
            font.pixelSize: 11
            wrapMode: Text.Wrap
        }
    }
}
