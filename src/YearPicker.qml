import QtQuick
import QtQuick.Controls

// The planner's year, set like a dial: the arrow above goes forward a year,
// the one below goes back. The year itself can be clicked and typed over;
// the mouse wheel and the ↑/↓ keys also step it. Four digits, 2026 or later.
// It is chosen once: after the planner is first opened it only shows.
Column {
    id: picker
    spacing: 2

    readonly property int minYear: 2026
    readonly property int year: Number(backend.coverYear)
    readonly property bool locked: backend.coverYearLocked
    property bool invalid: false
    readonly property color errorInk: win.darkPage ? "#f7768e" : "#a8322d"

    function commit(text) {
        if (/^[0-9]{4}$/.test(text) && Number(text) >= minYear) {
            backend.setCoverField("coverYear", text)
            invalid = false
            return true
        }
        invalid = true
        return false
    }

    function step(by) {
        const next = Math.max(minYear, Math.min(9999, year + by))
        if (next !== year)
            commit(String(next))
    }

    component Step: AbstractButton {
        id: stepButton
        property string iconName
        // Keeps its place when locked, so the year does not jump.
        opacity: picker.locked ? 0 : 1
        visible: opacity > 0 || !picker.locked
        anchors.horizontalCenter: parent.horizontalCenter
        width: 56
        height: 34
        hoverEnabled: true
        focusPolicy: Qt.NoFocus
        autoRepeat: true
        autoRepeatDelay: 400
        autoRepeatInterval: 90
        background: Rectangle {
            radius: 17
            color: stepButton.pressed ? Qt.alpha(win.ink, 0.12)
                 : stepButton.hovered && stepButton.enabled ? Qt.alpha(win.ink, 0.06) : "transparent"
        }
        contentItem: Icon {
            name: stepButton.iconName
            size: 22
            stroke: 2.2
            color: stepButton.enabled ? (stepButton.hovered ? win.ink : win.inkSoft)
                                      : Qt.alpha(win.inkSoft, 0.3)
        }
    }

    Step {
        objectName: "yearUp"
        iconName: "chevron-up"
        enabled: picker.year < 9999 && !picker.locked
        Accessible.name: qsTr("Next year")
        onClicked: picker.step(1)
    }

    TextInput {
        id: yearInput
        objectName: "coverYear"
        anchors.horizontalCenter: parent.horizontalCenter
        width: 200
        horizontalAlignment: TextInput.AlignHCenter
        text: backend.coverYear
        color: picker.invalid ? picker.errorInk : win.ink
        font.family: ui.display
        font.pixelSize: 64
        font.weight: Font.Bold
        maximumLength: 4
        readOnly: picker.locked
        activeFocusOnPress: !picker.locked
        inputMethodHints: Qt.ImhDigitsOnly
        validator: RegularExpressionValidator { regularExpression: /[0-9]{0,4}/ }
        selectByMouse: true
        selectionColor: theme.accent
        selectedTextColor: theme.accentForeground
        onTextEdited: picker.invalid = false
        onAccepted: {
            if (picker.commit(text))
                focus = false
        }
        onActiveFocusChanged: {
            if (activeFocus) {
                selectAll()
            } else {
                if (text !== backend.coverYear)
                    picker.commit(text)
                text = backend.coverYear
            }
        }
        Keys.onUpPressed: picker.step(1)
        Keys.onDownPressed: picker.step(-1)
        Connections {
            target: backend
            function onCoverChanged() {
                if (!yearInput.activeFocus || yearInput.text.length === 4)
                    yearInput.text = backend.coverYear
            }
        }
        HoverHandler { cursorShape: picker.locked ? Qt.ArrowCursor : Qt.IBeamCursor }
        WheelHandler {
            enabled: !picker.locked
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: function(event) { picker.step(event.angleDelta.y > 0 ? 1 : -1) }
        }
        // A thin rule shows it can be written on.
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.bottom
            visible: !picker.locked
            width: yearInput.activeFocus ? 150 : 60
            height: 1
            color: yearInput.activeFocus ? win.inkSoft : win.rule
            Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        }
    }

    Step {
        objectName: "yearDown"
        iconName: "chevron-down"
        enabled: picker.year > picker.minYear && !picker.locked
        Accessible.name: qsTr("Previous year")
        onClicked: picker.step(-1)
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        topPadding: 6
        text: picker.locked ? qsTr("This planner is for this year only.")
              : picker.invalid ? qsTr("Enter a four-digit year, 2026 or later.")
              : qsTr("Choose once: the year is fixed when the planner opens.")
        color: picker.invalid ? picker.errorInk : win.inkSoft
        font.pixelSize: 12
    }
}
