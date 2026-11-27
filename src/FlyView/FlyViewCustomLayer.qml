import QtQuick 2.12
import QtQuick.Controls 2.12
import QtQuick.Dialogs
import QtQuick.Layouts 1.12

import QtLocation
import QtPositioning
import QtQuick.Window
import QtQml.Models

import QGroundControl
import QGroundControl.Controls
import QGroundControl.FlyView
import QGroundControl.FlightMap

Item {
    id: _root

    property var occluders              // FlyViewOccluders
    property var customOccluders: []    // Rects of your controls
    property var mapControl             // FlyViewMap

    // 1. Phím tắt Ctrl + Tab chuyển đổi nhanh Drone
    Shortcut {
        sequence: "Ctrl+Tab"
        onActivated: {
            var manager = QGroundControl.multiVehicleManager;
            var list = manager.vehicles;
            if (list.count > 1) {
                var currentIndex = 0;
                for (var i = 0; i < list.count; i++) {
                    if (list.get(i) === manager.activeVehicle) {
                        currentIndex = i;
                        break;
                    }
                }
                var nextIndex = (currentIndex + 1) % list.count;
                manager.activeVehicle = list.get(nextIndex);
            }
        }
    }

    Row {
        id: multiVehicleStatusBar
        spacing: ScreenTools.defaultFontPixelWidth * 1.2

        anchors.top: parent.top
        anchors.topMargin: ScreenTools.defaultFontPixelHeight * 0.5
        anchors.horizontalCenter: parent.horizontalCenter
        z: 100

        Repeater {
            model: QGroundControl.multiVehicleManager.vehicles

            delegate: Rectangle {
                id: vehicleCard

                // 1. Đối tượng vehicle từ Repeater model
                readonly property var vehicleObj: object
                readonly property bool isActive: vehicleObj && vehicleObj === QGroundControl.multiVehicleManager.activeVehicle

                // 2. BẮT ĐÚNG THUỘC TÍNH READINESS VÀ HEALTH CHECKS TỪ CHUẨN QGC NGUYÊN BẢN
                readonly property var readinessObj: vehicleObj ? vehicleObj.readiness : null
                readonly property int readinessStatus: readinessObj ? readinessObj.status : VehicleReadiness.Status.Unknown
                readonly property bool healthSupported: vehicleObj && vehicleObj.healthAndArmingCheckReport ? vehicleObj.healthAndArmingCheckReport.supported : false
                readonly property bool healthWarnings: healthSupported && vehicleObj.healthAndArmingCheckReport.hasWarningsOrErrors
                readonly property bool isSyncing: readinessStatus === VehicleReadiness.Status.Syncing

                readonly property bool isArmed: vehicleObj ? vehicleObj.armed : false
                readonly property bool isUnderway: vehicleObj ? vehicleObj.underway : false
                readonly property bool isLanding: vehicleObj ? vehicleObj.landing : false
                readonly property bool isCommLost: vehicleObj ? vehicleObj.communicationLost : false

                readonly property string modeText: vehicleObj ? vehicleObj.flightMode : ""
                readonly property int vehicleId: vehicleObj ? vehicleObj.id : 0

                // 3. TÍNH CHỮ TRẠNG THÁI (Khớp 100% mainStatusText)
                readonly property string statusText: {
                    if (!vehicleObj) return qsTr("Disconnected")
                    if (isCommLost) return qsTr("Comms Lost")

                    if (isArmed) {
                        if (isUnderway) return qsTr("Flying")
                        if (isLanding) return qsTr("Landing")
                        return qsTr("ARMED")
                    }

                    if (readinessStatus === VehicleReadiness.Status.Ready) {
                        return qsTr("Ready")
                    }
                    return qsTr("Not Ready")
                }

                // 4. TÍNH MÀU NỀN TRẠNG THÁI (Khớp 100% _mainStatusBGColor)
                readonly property color statusBgColor: {
                    if (!vehicleObj || isCommLost) return "#D32F2F" // Đỏ (Lỗi/Mất kết nối)

                    if (isArmed) {
                        if (readinessStatus === VehicleReadiness.Status.NotReady) return "#D32F2F" // Đỏ
                        if (healthWarnings || readinessStatus === VehicleReadiness.Status.Unknown || isSyncing) return "#F57C00" // Vàng/Cam
                        return "#388E3C" // Xanh lá
                    }

                    // Trạng thái khi Disarmed
                    if (readinessStatus === VehicleReadiness.Status.Ready) {
                        return healthWarnings ? "#F57C00" : "#388E3C" // Có cảnh báo -> Vàng | Chuẩn -> Xanh lá
                    }
                    return (readinessStatus === VehicleReadiness.Status.NotReady) ? "#D32F2F" : "#F57C00" // NotReady -> Đỏ | Syncing/Unknown -> Vàng
                }

                width: cardLayout.implicitWidth + ScreenTools.defaultFontPixelWidth * 2
                height: ScreenTools.defaultFontPixelHeight * 2.2
                radius: 4

                color: isActive ? QGroundControl.globalPalette.buttonHighlight : Qt.rgba(0, 0, 0, 0.65)
                border.color: isActive ? QGroundControl.globalPalette.buttonHighlightText : Qt.rgba(1, 1, 1, 0.3)
                border.width: isActive ? 2 : 1

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        if (vehicleObj) {
                            QGroundControl.multiVehicleManager.activeVehicle = vehicleObj
                        }
                    }
                }

                Row {
                    id: cardLayout
                    anchors.centerIn: parent
                    spacing: ScreenTools.defaultFontPixelWidth * 0.8

                    // ID Drone
                    QGCLabel {
                        text: "Vehicle " + vehicleId
                        font.bold: true
                        color: isActive ? "#000000" : "#FFFFFF"
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    // Ô trạng thái (Cập nhật đồng bộ theo logic QGC mới)
                    Rectangle {
                        width: readyStatusText.implicitWidth + ScreenTools.defaultFontPixelWidth
                        height: readyStatusText.implicitHeight + 4
                        radius: 3
                        anchors.verticalCenter: parent.verticalCenter

                        color: statusBgColor

                        QGCLabel {
                            id: readyStatusText
                            text: statusText
                            color: "#FFFFFF"
                            font.pixelSize: ScreenTools.smallFontPixelSize
                            font.bold: true
                            anchors.centerIn: parent
                        }
                    }

                    // Chế độ bay (Manual, Position, Hold,...)
                    QGCLabel {
                        text: modeText
                        font.bold: true
                        color: isActive ? "#000000" : "#FFFFFF"
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }
        }
    }
}