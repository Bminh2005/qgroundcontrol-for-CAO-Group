import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import QGroundControl
import QGroundControl.Controls
import QGroundControl.FlyView

Rectangle {
    id: _root
    color: "#121722"

    // Contract tương thích với FlyView.qml & FlyViewWidgetLayer.qml
    property Item pipView
    property Item pipState: _pipState
    property bool pipMode: false
    property bool isSatelliteMap: true
    property bool pinchZoomDisabledByVirtualJoysticks: false
    readonly property var geoMap: null

    readonly property var _flySettings: QGroundControl.settingsManager.flyViewSettings
    readonly property var _activeVehicle: QGroundControl.multiVehicleManager.activeVehicle
    readonly property var _vehicles: QGroundControl.multiVehicleManager.vehicles
    readonly property real _gridSpacing: Math.max(0.1, _flySettings.indoorMapGridSize.rawValue)
    // 0: Pan/Zoom, 1: Click đặt Setpoint, 2: Click thêm Waypoint Mission
    property int interactionMode: 0
    property real defaultTargetZ: -1.5 // Hệ NED: Z âm là bay lên (1.5m)

    // Bảng màu riêng cho từng drone khi kết nối nhiều drone
    readonly property var _vehiclePalette: [
        "#FF3B30", "#007AFF", "#34C759", "#FF9500",
        "#AF52DE", "#5AC8FA", "#FFCC00", "#FF2D55"
    ]

    property real pixelsPerUnit: pipMode ? 18.0 : 45.0
    property real panX: 0.0
    property real panY: 0.0
    property bool swapXYForNED: false // false: X sang phải, Y lên trên; true: dùng cho NED (X=North lên trên, Y=East sang phải)

    function colorForVehicle(vehicle, index) {
        if (!vehicle) return _vehiclePalette[0]
        const idx = (vehicle.id > 0 ? (vehicle.id - 1) : index) % _vehiclePalette.length
        return _vehiclePalette[Math.max(0, idx)]
    }

    function mapToScreen(vx, vy) {
        const px = swapXYForNED ? vy : vx
        const py = swapXYForNED ? vx : vy
        return Qt.point(
            _root.width / 2 + panX + px * pixelsPerUnit,
            _root.height / 2 + panY - py * pixelsPerUnit
        )
    }
    function screenToMap(sx, sy) {
        const px = (sx - (_root.width / 2 + panX)) / pixelsPerUnit
        const py = ((_root.height / 2 + panY) - sy) / pixelsPerUnit
        return Qt.point(swapXYForNED ? py : px, swapXYForNED ? px : py)
    }

    function centerOnOrigin() {
        panX = 0
        panY = 0
        indoorCanvas.requestPaint()
    }

    function fitAllVehicles() {
        let minX = Infinity, maxX = -Infinity
        let minY = Infinity, maxY = -Infinity
        let count = 0

        for (let i = 0; i < _vehicles.count; i++) {
            const v = _vehicles.get(i)
            if (!v || !v.indoorTrajectoryPoints) continue
            const pts = v.indoorTrajectoryPoints.list()
            for (let j = 0; j < pts.length; j++) {
                const px = swapXYForNED ? pts[j].y : pts[j].x
                const py = swapXYForNED ? pts[j].x : pts[j].y
                minX = Math.min(minX, px); maxX = Math.max(maxX, px)
                minY = Math.min(minY, py); maxY = Math.max(maxY, py)
                count++
            }
            if (v.indoorTrajectoryPoints.hasValidPosition) {
                const cx = swapXYForNED ? v.indoorTrajectoryPoints.currentY : v.indoorTrajectoryPoints.currentX
                const cy = swapXYForNED ? v.indoorTrajectoryPoints.currentX : v.indoorTrajectoryPoints.currentY
                minX = Math.min(minX, cx); maxX = Math.max(maxX, cx)
                minY = Math.min(minY, cy); maxY = Math.max(maxY, cy)
                count++
            }
        }

        if (count === 0) {
            centerOnOrigin()
            return
        }

        const spanX = Math.max(1.0, maxX - minX)
        const spanY = Math.max(1.0, maxY - minY)
        const margin = 0.7
        pixelsPerUnit = Math.max(5.0, Math.min(400.0, Math.min((width * margin) / spanX, (height * margin) / spanY)))

        const midX = (minX + maxX) / 2
        const midY = (minY + maxY) / 2
        panX = -midX * pixelsPerUnit
        panY = midY * pixelsPerUnit
        indoorCanvas.requestPaint()
    }

    function clearAllTrajectories() {
        for (let i = 0; i < _vehicles.count; i++) {
            const v = _vehicles.get(i)
            if (v && v.indoorTrajectoryPoints) {
                v.indoorTrajectoryPoints.clear()
            }
        }
        indoorCanvas.requestPaint()
    }

    PipState {
        id: _pipState
        pipView: _root.pipView
        isDark: true
    }

    // Lắng nghe dữ liệu mới từ tất cả các drone
    Repeater {
        model: _vehicles
        Item {
            property var _v: object
            Connections {
                target: _v ? _v.indoorTrajectoryPoints : null
                function onPointAdded() { indoorCanvas.requestPaint() }
                function onTargetSetpointChanged() { indoorCanvas.requestPaint() }
                function onWaypointsChanged()      { indoorCanvas.requestPaint() }
                function onMissionStateChanged()   { indoorCanvas.requestPaint() }

                function onPointsCleared() { indoorCanvas.requestPaint() }
                function onCurrentPositionChanged() { indoorCanvas.requestPaint() }
            }
        }
    }

    Connections {
        target: _flySettings.indoorMapGridSize
        function onRawValueChanged() { indoorCanvas.requestPaint() }
    }

    onWidthChanged: indoorCanvas.requestPaint()
    onHeightChanged: indoorCanvas.requestPaint()
    onPanXChanged: indoorCanvas.requestPaint()
    onPanYChanged: indoorCanvas.requestPaint()
    onPixelsPerUnitChanged: indoorCanvas.requestPaint()
    onSwapXYForNEDChanged: indoorCanvas.requestPaint()

    Canvas {
        id: indoorCanvas
        anchors.fill: parent

        onPaint: {
            const ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)

            const cx = width / 2 + panX
            const cy = height / 2 + panY
            const stepPx = _gridSpacing * pixelsPerUnit

            // 1. Vẽ lưới tọa độ
            if (stepPx >= 10) {
                ctx.lineWidth = 1
                ctx.strokeStyle = "rgba(255, 255, 255, 0.08)"
                ctx.beginPath()
                const startX = cx % stepPx
                for (let x = startX; x < width; x += stepPx) {
                    ctx.moveTo(x, 0); ctx.lineTo(x, height)
                }
                const startY = cy % stepPx
                for (let y = startY; y < height; y += stepPx) {
                    ctx.moveTo(0, y); ctx.lineTo(width, y)
                }
                ctx.stroke()
            }

            // 2. Vẽ 2 trục tọa độ gốc (0, 0)
            ctx.lineWidth = 1.5
            ctx.strokeStyle = "rgba(255, 255, 255, 0.30)"
            ctx.beginPath()
            ctx.moveTo(0, cy); ctx.lineTo(width, cy)
            ctx.moveTo(cx, 0); ctx.lineTo(cx, height)
            ctx.stroke()

            // Nhãn gốc (0,0)
            ctx.fillStyle = "rgba(255, 255, 255, 0.55)"
            ctx.font = "11px sans-serif"
            ctx.fillText("(0, 0)", cx + 6, cy - 6)

            // 3. Vẽ quỹ đạo & vị trí từng drone
            for (let i = 0; i < _vehicles.count; i++) {
                const v = _vehicles.get(i)
                if (!v || !v.indoorTrajectoryPoints) continue

                const trackColor = colorForVehicle(v, i)
                const pts = v.indoorTrajectoryPoints.list()
                const isActive = (v === _activeVehicle)

                // Đường quỹ đạo
                if (pts.length > 1) {
                    ctx.strokeStyle = trackColor
                    ctx.lineWidth = isActive ? 3.0 : 2.0
                    ctx.lineJoin = "round"
                    ctx.lineCap = "round"
                    ctx.beginPath()
                    const p0 = mapToScreen(pts[0].x, pts[0].y)
                    ctx.moveTo(p0.x, p0.y)
                    for (let j = 1; j < pts.length; j++) {
                        const pj = mapToScreen(pts[j].x, pts[j].y)
                        ctx.lineTo(pj.x, pj.y)
                    }
                    ctx.stroke()
                }
                // Vẽ đường nối Waypoint Mission
                const wps = v.indoorTrajectoryPoints.waypoints
                if (wps && wps.length > 0) {
                    ctx.save()
                    ctx.strokeStyle = trackColor
                    ctx.lineWidth = 1.5
                    ctx.setLineDash([6, 4])
                    ctx.beginPath()
                    const wp0 = mapToScreen(wps[0].x, wps[0].y)
                    ctx.moveTo(wp0.x, wp0.y)
                    for (let w = 1; w < wps.length; w++) {
                        const wpw = mapToScreen(wps[w].x, wps[w].y)
                        ctx.lineTo(wpw.x, wpw.y)
                    }
                    ctx.stroke()
                    ctx.setLineDash([])

                    for (let w = 0; w < wps.length; w++) {
                        const wpscr = mapToScreen(wps[w].x, wps[w].y)
                        const isCur = (w === v.indoorTrajectoryPoints.currentWaypointIndex)
                        ctx.fillStyle = isCur ? "#FFCC00" : "#1E2532"
                        ctx.strokeStyle = trackColor
                        ctx.lineWidth = 2
                        ctx.beginPath()
                        ctx.arc(wpscr.x, wpscr.y, 9, 0, Math.PI * 2)
                        ctx.fill()
                        ctx.stroke()

                        ctx.fillStyle = isCur ? "#000000" : "#FFFFFF"
                        ctx.font = "bold 10px sans-serif"
                        ctx.fillText(String(w + 1), wpscr.x - 3, wpscr.y + 3.5)
                    }
                    ctx.restore()
                }

                // Vẽ dấu thập Target Setpoint hiện tại
                if (v.indoorTrajectoryPoints.hasTargetSetpoint) {
                    const tsp = mapToScreen(v.indoorTrajectoryPoints.targetX, v.indoorTrajectoryPoints.targetY)
                    ctx.save()
                    ctx.strokeStyle = "#FFCC00"
                    ctx.lineWidth = 2
                    ctx.beginPath()
                    ctx.moveTo(tsp.x - 8, tsp.y); ctx.lineTo(tsp.x + 8, tsp.y)
                    ctx.moveTo(tsp.x, tsp.y - 8); ctx.lineTo(tsp.x, tsp.y + 8)
                    ctx.stroke()
                    ctx.restore()
                }

                // Icon drone tại vị trí hiện tại
                if (v.indoorTrajectoryPoints.hasValidPosition) {
                    const vx = v.indoorTrajectoryPoints.currentX
                    const vy = v.indoorTrajectoryPoints.currentY
                    const vz = v.indoorTrajectoryPoints.currentZ
                    const sp = mapToScreen(vx, vy)
                    const headingRad = isNaN(v.heading.value) ? 0 : (v.heading.value * Math.PI / 180.0)

                    ctx.save()
                    ctx.translate(sp.x, sp.y)
                    ctx.rotate(headingRad)

                    // Mũi tên hướng của drone
                    ctx.fillStyle = trackColor
                    ctx.strokeStyle = "#FFFFFF"
                    ctx.lineWidth = 1.5
                    ctx.beginPath()
                    ctx.moveTo(0, -12)
                    ctx.lineTo(9, 10)
                    ctx.lineTo(0, 5)
                    ctx.lineTo(-9, 10)
                    ctx.closePath()
                    ctx.fill()
                    ctx.stroke()
                    ctx.restore()

                    if (!pipMode) {
                        ctx.fillStyle = trackColor
                        ctx.font = "bold 12px sans-serif"
                        ctx.fillText("V" + v.id, sp.x + 12, sp.y - 4)
                        ctx.fillStyle = "#E0E6F0"
                        ctx.font = "11px sans-serif"
                        ctx.fillText("(" + vx.toFixed(2) + ", " + vy.toFixed(2) + ", " + vz.toFixed(2) + ")", sp.x + 12, sp.y + 10)
                    }
                }
            }
        }
    }

    // Pan bằng chuột / cảm ứng
    MouseArea {
        anchors.fill: parent
        enabled: !pipMode
        property real lastX: 0
        property real lastY: 0
        onPressed: (mouse) => { lastX = mouse.x; lastY = mouse.y }
        onClicked: (mouse) => {
            if (!_activeVehicle || !_activeVehicle.indoorTrajectoryPoints) return
            if (interactionMode === 1) {
                const pt = screenToMap(mouse.x, mouse.y)
                _activeVehicle.indoorTrajectoryPoints.setTargetSetpoint(pt.x, pt.y, defaultTargetZ)
            } else if (interactionMode === 2) {
                const pt = screenToMap(mouse.x, mouse.y)
                _activeVehicle.indoorTrajectoryPoints.addWaypoint(pt.x, pt.y, defaultTargetZ)
            }
        }
        onPositionChanged: (mouse) => {
            if (pressed && interactionMode === 0) {
                panX += (mouse.x - lastX)
                panY += (mouse.y - lastY)
                lastX = mouse.x
                lastY = mouse.y
            }
        }
    }


    // Zoom bằng con lăn chuột
    WheelHandler {
        enabled: !pipMode
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: (event) => {
            const factor = event.angleDelta.y > 0 ? 1.15 : 0.87
            const newScale = Math.max(5.0, Math.min(500.0, pixelsPerUnit * factor))
            const ratio = newScale / pixelsPerUnit
            const mx = event.x - (_root.width / 2 + panX)
            const my = event.y - (_root.height / 2 + panY)
            panX -= mx * (ratio - 1)
            panY -= my * (ratio - 1)
            pixelsPerUnit = newScale
        }
    }

    // Zoom bằng chụm ngón tay
    PinchHandler {
        target: null
        enabled: !pipMode && !_root.pinchZoomDisabledByVirtualJoysticks
        onScaleChanged: (delta) => {
            pixelsPerUnit = Math.max(5.0, Math.min(500.0, pixelsPerUnit * delta))
        }
    }

    // Thanh điều khiển góc dưới phải (ẩn khi thu nhỏ PiP)
    RowLayout {
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottomMargin: ScreenTools.defaultFontPixelHeight * 1.2
        spacing: ScreenTools.defaultFontPixelWidth
        visible: !pipMode

        QGCButton {
            text: qsTr("Axes: %1 / %2").arg(_flySettings.indoorAxisXFact.rawValue).arg(_flySettings.indoorAxisYFact.rawValue)
            onClicked: axisSelector.open()
        }
        QGCButton {
            text: swapXYForNED ? qsTr("NED (N-Up)") : qsTr("XY Std")
            onClicked: swapXYForNED = !swapXYForNED
        }
        QGCButton {
            text: qsTr("Fit")
            onClicked: fitAllVehicles()
        }
        QGCButton {
            text: qsTr("Origin")
            onClicked: centerOnOrigin()
        }
        QGCButton {
            text: qsTr("Clear")
            onClicked: clearAllTrajectories()
        }
        QGCButton {
            text: interactionMode === 0 ? qsTr("Mode: View") : (interactionMode === 1 ? qsTr("Mode: Setpoint") : qsTr("Mode: Mission"))
            onClicked: interactionMode = (interactionMode + 1) % 3
        }
        QGCTextField {
            width: ScreenTools.defaultFontPixelWidth * 7
            text: defaultTargetZ.toFixed(1)
            onEditingFinished: {
                const val = parseFloat(text)
                if (!isNaN(val)) defaultTargetZ = val
            }
        }

        QGCButton {
            text: (_activeVehicle && _activeVehicle.indoorTrajectoryPoints && _activeVehicle.indoorTrajectoryPoints.missionRunning) ? qsTr("Stop Mission") : qsTr("Start Mission")
            onClicked: {
                if (!_activeVehicle || !_activeVehicle.indoorTrajectoryPoints) return
                if (_activeVehicle.indoorTrajectoryPoints.missionRunning)
                    _activeVehicle.indoorTrajectoryPoints.stopMission()
                else
                    _activeVehicle.indoorTrajectoryPoints.startMission()
            }
        }
        QGCButton {
            text: qsTr("Clear WPs")
            onClicked: {
                if (_activeVehicle && _activeVehicle.indoorTrajectoryPoints)
                    _activeVehicle.indoorTrajectoryPoints.clearWaypoints()
            }
        }
    }

    IndoorMapAxisSelector {
        id: axisSelector
        parent: Overlay.overlay
        anchors.centerIn: parent
    }
}