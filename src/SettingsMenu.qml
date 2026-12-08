import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Small preferences menu under the settings button.
Popup {
    id: menu
    objectName: "settingsMenu"
    width: 280
    padding: 8
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    property Item anchorItem
    property real closedAt: 0
    onClosed: closedAt = Date.now()

    // The button press that closes the menu must not open it again.
    function toggle() {
        if (opened)
            close()
        else if (Date.now() - closedAt > 250)
            open()
    }

    onAboutToShow: {
        const p = anchorItem.mapToItem(win.contentItem, anchorItem.width, anchorItem.height)
        x = Math.max(8, Math.min(p.x - width, win.width - width - 8))
        y = p.y + 8
    }

    background: Rectangle {
        radius: ui.radius
        color: ui.overlay
        border.color: ui.borderStrong
    }

    component ToggleRow: AbstractButton {
        id: row
        property string iconName

        property string hint
        property bool on
        signal flipped()
        Layout.fillWidth: true
        implicitHeight: hint === "" ? 40 : 50
        hoverEnabled: true
        onClicked: flipped()
        background: Rectangle {
            radius: ui.radiusSm
            color: row.hovered ? ui.hover : "transparent"
        }
        contentItem: RowLayout {
            spacing: 10
            Icon {
                Layout.leftMargin: 8
                name: row.iconName
                size: 17
                color: ui.textMuted
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Text { text: row.text; color: ui.text; font.pixelSize: 13 }
                Text {
                    visible: row.hint !== ""
                    Layout.fillWidth: true
                    text: row.hint
                    color: ui.textFaint
                    font.pixelSize: 11
                    elide: Text.ElideRight
                }
            }
            // A compact switch drawn here so it matches the rest of the menu.
            Rectangle {
                Layout.rightMargin: 8
                width: 34
                height: 20
                radius: 10
                color: row.on ? theme.accent : ui.borderStrong
                Behavior on color { ColorAnimation { duration: 140 } }
                Rectangle {
                    width: 14
                    height: 14
                    radius: 7
                    y: 3
                    x: row.on ? parent.width - width - 3 : 3
                    color: row.on ? theme.accentForeground : ui.text
                    Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                }
            }
        }
    }

    contentItem: ColumnLayout {
        spacing: 2

        Text {
            Layout.leftMargin: 8
            Layout.topMargin: 4
            Layout.bottomMargin: 4
            text: qsTr("Settings")
            color: ui.textMuted
            font.pixelSize: 11
            font.weight: Font.DemiBold
            font.letterSpacing: 0.2
        }

        ToggleRow {
            objectName: "settingsSound"
            iconName: backend.soundEnabled ? "volume" : "volume-off"
            text: qsTr("Sound")
            hint: qsTr("Soft page-turn sound")
            on: backend.soundEnabled
            onFlipped: {
                const enable = !backend.soundEnabled
                backend.setSoundEnabled(enable)
                if (enable)
                    backend.playPageSound()
            }
        }
        ToggleRow {
            objectName: "settingsDark"
            iconName: win.darkPage ? "moon" : "sun"
            text: qsTr("Dark page")
            hint: qsTr("Black paper for night writing")
            on: win.darkPage
            onFlipped: win.darkPage = !win.darkPage
        }
        ToggleRow {
            iconName: "calendar"
            text: qsTr("Month openings")
            hint: qsTr("Theme and quote at each new month")
            on: win.monthIntroEnabled
            onFlipped: win.monthIntroEnabled = !win.monthIntroEnabled
        }
        ToggleRow {
            objectName: "settingsPageTurn"
            iconName: "book"
            text: qsTr("Page-turn animation")
            hint: qsTr("Pages turn in 3D with the arrow keys")
            on: win.pageTurnEnabled
            onFlipped: win.pageTurnEnabled = !win.pageTurnEnabled
        }
        ToggleRow {
            iconName: "sidebar"
            text: qsTr("Sidebar")
            hint: "Ctrl+B"
            on: win.sidebarOpen
            enabled: win.width >= 1000
            onFlipped: win.sidebarOpen = !win.sidebarOpen
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            Layout.topMargin: 4
            Layout.bottomMargin: 4
            color: ui.border
        }

        component ActionRow: AbstractButton {
            id: actionRow
            property string iconName
            property string hint
            Layout.fillWidth: true
            implicitHeight: 50
            hoverEnabled: true
            background: Rectangle {
                radius: ui.radiusSm
                color: actionRow.hovered ? ui.hover : "transparent"
            }
            contentItem: RowLayout {
                spacing: 10
                Icon { Layout.leftMargin: 8; name: actionRow.iconName; size: 17; color: ui.textMuted }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text { text: actionRow.text; color: ui.text; font.pixelSize: 13 }
                    Text {
                        Layout.fillWidth: true
                        text: actionRow.hint
                        color: ui.textMuted
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                }
            }
        }

        ActionRow {
            objectName: "settingsExport"
            iconName: "download"
            text: qsTr("Export everything")
            hint: qsTr("All planners and pictures as a .zip")
            onClicked: {
                menu.close()
                exportDialog.open()
            }
        }
        ActionRow {
            objectName: "settingsImport"
            iconName: "upload"
            text: qsTr("Import from a .zip")
            hint: qsTr("Replaces the current data after a backup")
            onClicked: {
                menu.close()
                importDialog.open()
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            Layout.topMargin: 4
            Layout.bottomMargin: 4
            color: ui.border
        }

        AbstractButton {
            objectName: "settingsHelp"
            Layout.fillWidth: true
            implicitHeight: 40
            hoverEnabled: true
            onClicked: {
                menu.close()
                win.helpVisible = true
            }
            background: Rectangle {
                radius: ui.radiusSm
                color: parent.hovered ? ui.hover : "transparent"
            }
            contentItem: RowLayout {
                spacing: 10
                Icon { Layout.leftMargin: 8; name: "help"; size: 17; color: ui.textMuted }
                Text { Layout.fillWidth: true; text: qsTr("Keyboard shortcuts"); color: ui.text; font.pixelSize: 13 }
                Text { Layout.rightMargin: 10; text: "F1"; color: ui.textFaint; font.pixelSize: 11 }
            }
        }
    }
}
