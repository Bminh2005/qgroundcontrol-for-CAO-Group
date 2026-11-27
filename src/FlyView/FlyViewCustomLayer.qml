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

                    readonly property var vehicleObj: object
                    readonly property bool isActive: vehicleObj === QGroundControl.multiVehicleManager.activeVehicle

                    width: cardLayout.implicitWidth + ScreenTools.defaultFontPixelWidth * 2
                    height: ScreenTools.defaultFontPixelHeight * 2.2
                    radius: 4

                    // Active: Màu nổi bật chủ đạo | Unselected: Màu đen mờ HUD (độ trong suốt 65%)
                    color: isActive ? QGroundControl.globalPalette.buttonHighlight : Qt.rgba(0, 0, 0, 0.65)
                    border.color: isActive ? QGroundControl.globalPalette.buttonHighlightText : Qt.rgba(1, 1, 1, 0.3)
                    border.width: isActive ? 2 : 1

                    MouseArea {
                        anchors.fill: parent
                        onClicked: QGroundControl.multiVehicleManager.activeVehicle = vehicleObj
                    }

                    Row {
                        id: cardLayout
                        anchors.centerIn: parent
                        spacing: ScreenTools.defaultFontPixelWidth * 0.8

                        // 1. Tên & ID Drone (Ép màu trắng #FFFFFF cho thẻ unselected)
                        QGCLabel {
                            text: "Vehicle " + vehicleObj.id
                            font.bold: true
                            color: isActive ? "#000000" : "#FFFFFF"
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        // 2. Ô trạng thái Ready / ARMED / Standby
                        Rectangle {
                            width: readyStatusText.implicitWidth + ScreenTools.defaultFontPixelWidth
                            height: readyStatusText.implicitHeight + 4
                            radius: 3
                            anchors.verticalCenter: parent.verticalCenter

                            color: {
                                if (vehicleObj.armed) return "#D32F2F"
                                if (vehicleObj.readyToFlyAvailable) {
                                    return vehicleObj.readyToFly ? "#388E3C" : "#F57C00"
                                }
                                return "#757575"
                            }

                            QGCLabel {
                                id: readyStatusText
                                text: {
                                    if (vehicleObj.armed) return "ARMED"
                                    if (vehicleObj.readyToFlyAvailable) {
                                        return vehicleObj.readyToFly ? "Ready" : "Not Ready"
                                    }
                                    return "Standby"
                                }
                                color: "#FFFFFF"
                                font.pixelSize: ScreenTools.smallFontPixelSize
                                font.bold: true
                                anchors.centerIn: parent
                            }
                        }

                        // 3. Chế độ bay (Ép màu trắng #FFFFFF cho thẻ unselected)
                        QGCLabel {
                            text: vehicleObj.flightMode
                            font.bold: true
                            color: isActive ? "#000000" : "#FFFFFF"
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }
            }
        }
}