import QtQuick
import QtQuick.Window

// Turns the page in 3D when stepping one day forward or back. The page that
// leaves is a frozen picture of itself; the page that arrives is drawn live.
// Everything here exists only while a turn is running: when idle the book is
// rendered exactly as it is, with no extra passes.
Item {
    id: turner
    objectName: "pageTurn"

    required property Item singlePage
    required property Item leftPage
    required property Item rightPage
    property bool spread: false
    property int duration: 620
    // Optional custom page-stepping hook: function(delta) -> bool (moved).
    property var stepFunc: null

    readonly property bool busy: phase !== ""
    // "" idle, "grab" waiting for the snapshot, "run" animating.
    property string phase: ""
    property int dir: 0
    property real progress: 0
    property var shots: ({})
    property int queued: 0
    property bool hurry: false
    // Dragging by hand: the pointer sets progress; on release the page
    // either completes the turn or falls back and the day is restored.
    property bool manual: false
    property real dragAt: 0
    property int released: 0     // 0 still held, 1 let go to turn, -1 let go to cancel
    property bool cancelling: false

    signal turnFinished()

    function beginDrag(delta) {
        if (busy)
            return false
        manual = true
        dragAt = 0
        released = 0
        start(delta)
        return phase !== ""
    }

    function dragTo(amount) {
        dragAt = Math.max(0, Math.min(1, amount))
        if (phase === "run" && manual)
            progress = dragAt
    }

    function endDrag(commit) {
        if (!manual)
            return
        released = commit ? 1 : -1
        if (phase === "run")
            settle()
    }

    // Lets the page finish from where the hand left it.
    function settle() {
        manual = false
        cancelling = released < 0
        anim.from = progress
        anim.to = cancelling ? 0 : 1
        const left = cancelling ? progress : 1 - progress
        anim.duration = Math.max(140, duration * left)
        anim.easing.type = Easing.OutCubic
        anim.restart()
    }

    function turn(delta) {
        if (manual)
            return
        if (phase === "grab") {
            queued = delta
            return
        }
        if (phase === "run") {
            // A held key: finish this turn at once and go on, a bit faster.
            anim.stop()
            reset()
            hurry = true
        }
        start(delta)
    }

    function start(delta) {
        dir = delta
        phase = "grab"
        const sheets = spread ? [leftPage, rightPage] : [singlePage]
        const dpr = Screen.devicePixelRatio
        let pending = sheets.length
        shots = ({})
        for (const sheet of sheets) {
            const ok = sheet.grabToImage(function(result) {
                shots[sheet.objectName] = result.url
                if (--pending === 0)
                    begin()
            }, Qt.size(Math.ceil(sheet.width * dpr), Math.ceil(sheet.height * dpr)))
            if (!ok) {
                phase = ""
                if (!manual) {
                    if (stepFunc) stepFunc(delta)
                    else backend.stepDay(delta)
                }
                manual = false
                return
            }
        }
    }

    function begin() {
        let moved = false
        if (stepFunc) {
            moved = stepFunc(dir)
        } else {
            const before = backend.date
            backend.stepDay(dir)
            moved = (backend.date !== before)
        }
        if (!moved || backend.coverMode) {
            reset()
            return
        }
        const s = shots
        if (spread) {
            // The leaving page carries the arriving page on its back.
            if (dir > 0) {
                flip.target = rightPage
                flip.mirror = 0
                flip.frontSource = frozenRight
                flip.backSource = liveLeft
                under.target = leftPage
                under.source = s[leftPage.objectName]
            } else {
                flip.target = leftPage
                flip.mirror = 1
                flip.frontSource = frozenLeft
                flip.backSource = liveRight
                under.target = rightPage
                under.source = s[rightPage.objectName]
            }
            frozenLeft.source = s[leftPage.objectName]
            frozenRight.source = s[rightPage.objectName]
            flip.hasBack = 1
        } else {
            flip.target = singlePage
            flip.hasBack = 0
            frozenSingle.source = s[singlePage.objectName]
            flip.frontSource = frozenSingle
            under.target = null
            // Forward the page swings off to the left over the coil; back it
            // swings away to the right and yesterday is underneath.
            flip.mirror = dir > 0 ? 0 : 1
        }
        phase = "run"
        if (manual) {
            progress = dragAt
            if (released !== 0)
                settle()
            return
        }
        progress = 0
        anim.from = 0
        anim.to = 1
        anim.duration = hurry ? duration * 0.5 : duration
        anim.easing.type = Easing.InOutSine
        hurry = false
        anim.restart()
    }

    function finish() {
        // A cancelled drag puts the page back as it was.
        const cancelled = cancelling
        if (cancelling) {
            if (stepFunc) stepFunc(-dir)
            else backend.stepDay(-dir)
            cancelling = false
        }
        reset()
        if (!cancelled && !busy)
            turnFinished()
    }

    // Stops a running turn at one moment; used by screenshot tests.
    function hold(at) {
        anim.stop()
        progress = at
    }

    function reset() {
        phase = ""
        manual = false
        released = 0
        flip.target = null
        under.target = null
        under.source = ""
        frozenLeft.source = ""
        frozenRight.source = ""
        frozenSingle.source = ""
        shots = ({})
        if (queued !== 0) {
            const next = queued
            queued = 0
            start(next)
        }
    }

    NumberAnimation {
        id: anim
        target: turner
        property: "progress"
        easing.type: Easing.InOutSine
        onFinished: turner.finish()
    }

    // Snapshots, used as textures only.
    Image { id: frozenLeft; visible: false; cache: false; smooth: true }
    Image { id: frozenRight; visible: false; cache: false; smooth: true }
    Image { id: frozenSingle; visible: false; cache: false; smooth: true }
    ShaderEffectSource {
        id: liveLeft
        sourceItem: turner.phase === "run" && turner.spread ? turner.leftPage : null
        visible: false
        textureSize: Qt.size(turner.leftPage.width * Screen.devicePixelRatio, turner.leftPage.height * Screen.devicePixelRatio)
    }
    ShaderEffectSource {
        id: liveRight
        sourceItem: turner.phase === "run" && turner.spread ? turner.rightPage : null
        visible: false
        textureSize: Qt.size(turner.rightPage.width * Screen.devicePixelRatio, turner.rightPage.height * Screen.devicePixelRatio)
    }

    // The page that stays put while the other one turns over it.
    Image {
        id: under
        property Item target: null
        visible: target !== null && turner.phase === "run"
        x: target ? target.x : 0
        y: target ? target.y : 0
        width: target ? target.width : 0
        height: target ? target.height : 0
        cache: false
        smooth: true
    }

    // Shade cast on the page being uncovered, deepest near the hinge.
    Rectangle {
        readonly property Item page: turner.spread ? (turner.dir > 0 ? turner.rightPage : turner.leftPage) : turner.singlePage
        visible: turner.phase === "run"
        x: page.x
        y: page.y
        width: page.width
        height: page.height
        radius: 6
        opacity: 0.28 * Math.sin(Math.PI * turner.progress)
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: turner.dir < 0 ? "transparent" : "#000000" }
            GradientStop { position: 0.5; color: Qt.rgba(0, 0, 0, 0.35) }
            GradientStop { position: 1.0; color: turner.dir < 0 ? "#000000" : "transparent" }
        }
    }

    ShaderEffect {
        id: flip
        property Item target: null
        visible: target !== null && turner.phase === "run"
        x: target ? target.x : 0
        y: target ? target.y : 0
        width: target ? target.width : 1
        height: target ? target.height : 1

        property var frontSource: frozenSingle
        property var backSource: frozenSingle
        property variant front: frontSource
        property variant back: backSource
        property real progress: turner.progress
        property real mirror: 0
        property real pageW: width
        property real pageH: height
        // Looking straight down the hinge keeps the bound edge still.
        property real eyeX: mirror > 0.5 ? width : 0
        property real eyeY: turner.height / 2 - y
        property real depth: Math.max(2600, width * 4.2)
        property real hasBack: 0
        // A single sheet has no left page to land on: it fades as it lies down.
        property real topLead: turner.dir < 0 ? 1 : 0
        property real fade: turner.spread ? 1 : 1 - Math.max(0, Math.min(1, (turner.progress - 0.55) / 0.35))
        property color backColor: win.paper

        mesh: GridMesh { resolution: Qt.size(24, 40) }
        blending: true
        vertexShader: "qrc:/shaders/pageturn.vert.qsb"
        fragmentShader: "qrc:/shaders/pageturn.frag.qsb"
    }
}
