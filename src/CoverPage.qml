import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts

// The first sheet of the book: practical identity details at the top and the
// spirit of the year at the bottom, where the notebook's introduction belongs.
Item {
    id: cover
    objectName: "coverPage"

    readonly property bool narrow: width < 660
    readonly property int pad: win.compact ? 14 : 28

    property var identityFields: [
        { key: "coverOwner", label: qsTr("Full name"), hint: "" },
        { key: "coverYear", label: qsTr("Year"), hint: "" }
    ]

    RegularExpressionValidator {
        id: yearValidator
        // Four digits, with 2026 as the earliest accepted year.
        regularExpression: /^(202[6-9]|20[3-9][0-9]|2[1-9][0-9]{2}|[3-9][0-9]{3})$/
    }

    Flickable {
        id: coverFlick
        anchors.fill: parent
        contentWidth: width
        contentHeight: coverContent.height + cover.pad * 2
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: coverContent
            x: (coverFlick.width - width) / 2
            y: cover.pad
            width: Math.min(coverFlick.width - cover.pad * 2, 780)
            height: Math.max(implicitHeight, coverFlick.height - cover.pad * 2)
            spacing: win.compact ? 10 : 18

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Label {
                        text: qsTr("Ajandist")
                        color: win.ink
                        font.family: "Noto Serif, Liberation Serif"
                        font.pixelSize: win.compact ? 24 : 34
                        font.bold: true
                    }
                }
                Label {
                    text: backend.coverYear
                    color: win.inkSoft
                    opacity: 0.55
                    font.family: "Noto Serif, Liberation Serif"
                    font.pixelSize: win.compact ? 40 : 72
                    font.bold: true
                    horizontalAlignment: Text.AlignRight
                }
            }

            // Identity card sits at the top of the opening page.
            GridLayout {
                Layout.fillWidth: true
                columns: cover.narrow ? 1 : 2
                rowSpacing: win.compact ? 8 : 12
                columnSpacing: win.compact ? 18 : 28

                Rectangle {
                    Layout.fillWidth: true
                    Layout.columnSpan: cover.narrow ? 1 : 2
                    Layout.preferredHeight: 1
                    color: win.rule
                    opacity: 0.7
                }

                Repeater {
                    model: cover.identityFields
                    delegate: ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Label {
                            text: modelData.label
                            color: win.inkSoft
                            font.pixelSize: 11
                        }
                        TextField {
                            id: identityInput
                            readonly property bool isYear: modelData.key === "coverYear"
                            Layout.fillWidth: true
                            Layout.preferredHeight: win.compact ? 30 : 34
                            // The year box starts empty: the stored year already
                            // lives in the cover data and is shown in the top bar.
                            text: isYear ? "" : backend[modelData.key]
                            placeholderText: modelData.hint
                            placeholderTextColor: win.inkSoft
                            maximumLength: modelData.key === "coverYear" ? 4 : 30
                            inputMethodHints: modelData.key === "coverYear" ? Qt.ImhDigitsOnly
                                                                             : Qt.ImhNone
                            validator: modelData.key === "coverYear" ? yearValidator : null
                            color: win.textColor
                            selectedTextColor: "#f5efe6"
                            selectionColor: theme.accent
                            font.family: win.textFont
                            font.pixelSize: win.compact ? 12 : 14
                            padding: 6
                            leftInset: 0
                            rightInset: 0
                            topInset: 0
                            bottomInset: 0
                            background: Rectangle {
                                radius: Math.min(4, theme.radius)
                                color: win.darkPage ? "#151515" : "#ffffff"
                                opacity: 0.35
                                border.color: win.rule
                                border.width: 1
                            }
                            onTextChanged: {
                                if (text !== backend[modelData.key])
                                    backend.setCoverField(modelData.key, text)
                            }
                            onEditingFinished: {
                                if (isYear
                                    && !/^(202[6-9]|20[3-9][0-9]|2[1-9][0-9]{2}|[3-9][0-9]{3})$/.test(text))
                                    text = ""
                            }
                            Connections {
                                target: backend
                                function onCoverChanged() {
                                    // The year box stays blank; its value is
                                    // kept in the cover data, not shown here.
                                    if (isYear)
                                        return
                                    if (identityInput.text !== backend[modelData.key])
                                        identityInput.text = backend[modelData.key]
                                }
                            }
                        }
                    }
                }
            }

            // Writing spaces: each question stays visible at the top of its box.
            ColumnLayout {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: Math.min(coverContent.width, 620)
                // One blank line of breathing room between the boxes.
                spacing: Math.round((win.compact ? 12 : 14) * 1.5)

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: firstBox.implicitHeight + (win.compact ? 16 : 20)
                    radius: Math.min(4, theme.radius)
                    color: win.darkPage ? "#59151515" : "#59ffffff"
                    border.color: win.rule
                    border.width: 1

                    ColumnLayout {
                        id: firstBox
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.leftMargin: win.compact ? 8 : 10
                        anchors.rightMargin: win.compact ? 8 : 10
                        anchors.topMargin: win.compact ? 8 : 10
                        spacing: 4

                        Label {
                            Layout.fillWidth: true
                            text: qsTr("What is my purpose in life, what do I want?")
                            color: win.inkSoft
                            font.family: win.textFont
                            font.pixelSize: win.compact ? 11 : 12
                            font.bold: true
                            wrapMode: Text.WordWrap
                        }

                        TextArea {
                            id: themeInput
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.max(win.compact ? 34 : 38,
                                                             contentHeight + 4)
                            text: backend.coverTheme
                            color: win.textColor
                            selectedTextColor: "#f5efe6"
                            selectionColor: theme.accent
                            font.family: win.textFont
                            font.pixelSize: win.compact ? 12 : 14
                            padding: 0
                            leftInset: 0
                            rightInset: 0
                            topInset: 0
                            bottomInset: 0
                            wrapMode: TextEdit.Wrap
                            background: null
                            onTextChanged: {
                                if (text !== backend.coverTheme)
                                    backend.setCoverField("coverTheme", text)
                            }
                            Connections {
                                target: backend
                                function onCoverChanged() {
                                    if (themeInput.text !== backend.coverTheme)
                                        themeInput.text = backend.coverTheme
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: secondBox.implicitHeight + (win.compact ? 16 : 20)
                    radius: Math.min(4, theme.radius)
                    color: win.darkPage ? "#59151515" : "#59ffffff"
                    border.color: win.rule
                    border.width: 1

                    ColumnLayout {
                        id: secondBox
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.leftMargin: win.compact ? 8 : 10
                        anchors.rightMargin: win.compact ? 8 : 10
                        anchors.topMargin: win.compact ? 8 : 10
                        spacing: 4

                        Label {
                            Layout.fillWidth: true
                            text: qsTr("What is your biggest goal this year?")
                            color: win.inkSoft
                            font.family: win.textFont
                            font.pixelSize: win.compact ? 11 : 12
                            font.bold: true
                            wrapMode: Text.WordWrap
                        }

                        TextArea {
                            id: intentionInput
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.max(win.compact ? 34 : 38,
                                                             contentHeight + 4)
                            text: backend.coverIntention
                            color: win.textColor
                            selectedTextColor: "#f5efe6"
                            selectionColor: theme.accent
                            font.family: win.textFont
                            font.pixelSize: win.compact ? 12 : 14
                            padding: 0
                            leftInset: 0
                            rightInset: 0
                            topInset: 0
                            bottomInset: 0
                            wrapMode: TextEdit.Wrap
                            background: null
                            onTextChanged: {
                                if (text !== backend.coverIntention)
                                    backend.setCoverField("coverIntention", text)
                            }
                            Connections {
                                target: backend
                                function onCoverChanged() {
                                    if (intentionInput.text !== backend.coverIntention)
                                        intentionInput.text = backend.coverIntention
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: thirdBox.implicitHeight + (win.compact ? 16 : 20)
                    radius: Math.min(4, theme.radius)
                    color: win.darkPage ? "#59151515" : "#59ffffff"
                    border.color: win.rule
                    border.width: 1

                    ColumnLayout {
                        id: thirdBox
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.leftMargin: win.compact ? 8 : 10
                        anchors.rightMargin: win.compact ? 8 : 10
                        anchors.topMargin: win.compact ? 8 : 10
                        spacing: 4

                        Label {
                            Layout.fillWidth: true
                            text: qsTr("Note to myself")
                            color: win.inkSoft
                            font.family: win.textFont
                            font.pixelSize: win.compact ? 11 : 12
                            font.bold: true
                            wrapMode: Text.WordWrap
                        }

                        TextArea {
                            id: noteInput
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.max(win.compact ? 34 : 38,
                                                             contentHeight + 4)
                            text: backend.coverNote
                            color: win.textColor
                            selectedTextColor: "#f5efe6"
                            selectionColor: theme.accent
                            font.family: win.textFont
                            font.pixelSize: win.compact ? 12 : 14
                            padding: 0
                            leftInset: 0
                            rightInset: 0
                            topInset: 0
                            bottomInset: 0
                            wrapMode: TextEdit.Wrap
                            background: null
                            onTextChanged: {
                                if (text !== backend.coverNote)
                                    backend.setCoverField("coverNote", text)
                            }
                            Connections {
                                target: backend
                                function onCoverChanged() {
                                    if (noteInput.text !== backend.coverNote)
                                        noteInput.text = backend.coverNote
                                }
                            }
                        }
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: win.compact ? 12 : 24
            }
        }
    }
}
