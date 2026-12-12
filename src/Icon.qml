import QtQuick
import QtQuick.Shapes

// Line icons drawn on a 24×24 grid with Qt Quick Shapes, so they stay crisp
// at any size and need no image plugin. Pick one by `name`.
Item {
    id: icon

    property string name: ""
    property color color: "#ecebef"
    property real size: 18
    property real stroke: 2

    readonly property var paths: ({
        "chevron-left": "M15 18 9 12 15 6",
        "chevron-right": "M9 18 15 12 9 6",
        "chevron-down": "M6 9 12 15 18 9",
        "chevron-up": "M6 15 12 9 18 15",
        "calendar": "M8 2v4M16 2v4M3 10h18M5 4h14a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2z",
        "bell": "M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9M10.3 21a1.94 1.94 0 0 0 3.4 0",
        "sliders": "M4 21v-7M4 10V3M12 21v-9M12 8V3M20 21v-5M20 12V3M1 14h6M9 8h6M17 16h6",
        "book": "M2 4h6a4 4 0 0 1 4 4v13a3 3 0 0 0-3-3H2zM22 4h-6a4 4 0 0 0-4 4v13a3 3 0 0 1 3-3h7z",
        "pen": "M12 20h9M16.5 3.5a2.12 2.12 0 0 1 3 3L7 19l-4 1 1-4z",
        "highlighter": "M9 11l-6 6v3h9l3-3M22 12l-4.6 4.6a2 2 0 0 1-2.8 0l-5.2-5.2a2 2 0 0 1 0-2.8L14 4",
        "eraser": "M7 21 2.7 16.7a1 1 0 0 1 0-1.4l10-10a1 1 0 0 1 1.4 0l5.6 5.6a1 1 0 0 1 0 1.4L11 21M22 21H7M5 11l9 9",
        "undo": "M3 7v6h6M21 17a9 9 0 0 0-15-6.7L3 13",
        "redo": "M21 7v6h-6M3 17a9 9 0 0 1 15-6.7l3 2.7",
        "trash": "M3 6h18M19 6v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V6M8 6V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2",
        "sidebar": "M5 3h14a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2zM9 3v18",
        "smile": "M12 22a10 10 0 1 0 0-20 10 10 0 0 0 0 20zM8 14s1.5 2 4 2 4-2 4-2M9 9h.01M15 9h.01",
        "type": "M4 7V4h16v3M9 20h6M12 4v16",
        "plus": "M12 5v14M5 12h14",
        "x": "M18 6 6 18M6 6l12 12",
        "check": "M20 6 9 17l-5-5",
        "agenda": "M12 22a10 10 0 1 0 0-20 10 10 0 0 0 0 20zM12 6v6l4 2",
        "lines": "M4 7h16M4 12h16M4 17h16",
        "grid": "M5 3h14a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2zM3 9h18M3 15h18M9 3v18M15 3v18",
        "dots": "M7 7h.01M12 7h.01M17 7h.01M7 12h.01M12 12h.01M17 12h.01M7 17h.01M12 17h.01M17 17h.01",
        "blank": "M6 3h12a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2z",
        "moon": "M12 3a6 6 0 0 0 9 9 9 9 0 1 1-9-9z",
        "sun": "M12 16a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2M6.3 17.7l-1.4 1.4M19.1 4.9l-1.4 1.4",
        "volume": "M11 5 6 9H2v6h4l5 4zM15.5 8.5a5 5 0 0 1 0 7M19 5a10 10 0 0 1 0 14",
        "volume-off": "M11 5 6 9H2v6h4l5 4zM22 9l-6 6M16 9l6 6",
        "help": "M12 22a10 10 0 1 0 0-20 10 10 0 0 0 0 20zM9.1 9a3 3 0 0 1 5.8 1c0 2-3 3-3 3M12 17h.01",
        "tag": "M12 2H2v10l9.3 9.3a2.4 2.4 0 0 0 3.4 0l6.6-6.6a2.4 2.4 0 0 0 0-3.4zM7 7h.01",
        "notebook": "M2 6h4M2 10h4M2 14h4M2 18h4M8 2h10a2 2 0 0 1 2 2v16a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2zM10 7h6",
        "list": "M9 6h12M9 12h12M9 18h12M4 5.5l1 1 2-2M4 11.5l1 1 2-2M4 17.5l1 1 2-2",
        "search": "M11 19a8 8 0 1 0 0-16 8 8 0 0 0 0 16zM21 21l-4.35-4.35",
        "image": "M5 3h14a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2zM8.5 10a1.5 1.5 0 1 0 0-3 1.5 1.5 0 0 0 0 3zM21 15l-5-5L5 21",
        "download": "M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4M7 10l5 5 5-5M12 15V3",
        "upload": "M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4M17 8l-5-5-5 5M12 3v12",
        "resize": "M21 15v6h-6M21 21l-7-7",
        "rotate": "M21 12a9 9 0 1 1-2.64-6.36L21 8M21 3v5h-5",
        "edit": "M17 3a2.85 2.85 0 1 1 4 4L7.5 20.5 2 22l1.5-5.5z",
        "bullet-list": "M8 6h13M8 12h13M8 18h13M3 6h.01M3 12h.01M3 18h.01",
        "palette": "M12 2a10 10 0 1 0 0 20c1.4 0 2.5-1.1 2.5-2.5 0-.6-.2-1.2-.6-1.6-.4-.4-.6-1-.6-1.6a2.3 2.3 0 0 1 2.3-2.3H18a4 4 0 0 0 4-4c0-4.4-4.5-8-10-8zM7.5 12.5h.01M9.5 8.5h.01M14.5 8.5h.01M16.5 12.5h.01",
        "shape-triangle": "M12 4 21 20H3z",
        "shape-rect": "M4 4h16v16H4z",
        "shape-circle": "M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18z",
        "shape-heart": "M12 21s-8-5.2-8-11a4.5 4.5 0 0 1 8-2.8A4.5 4.5 0 0 1 20 10c0 5.8-8 11-8 11z",
        "shape-star": "M12 3l2.9 5.9 6.5.9-4.7 4.6 1.1 6.5L12 17.8 6.2 20.9l1.1-6.5L2.6 9.8l6.5-.9z",
        "shape-arrow": "M5 19 19 5M10 5h9v9"
    })

    implicitWidth: size
    implicitHeight: size
    width: size
    height: size

    Shape {
        anchors.centerIn: parent
        width: 24
        height: 24
        scale: icon.size / 24
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: icon.color
            strokeWidth: icon.name === "dots" ? icon.stroke * 1.6 : icon.stroke
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: icon.paths[icon.name] || "" }
        }
    }
}
