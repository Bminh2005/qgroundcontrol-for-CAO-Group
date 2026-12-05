import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import QGroundControl
import QGroundControl.Controls

Popup {
    id: _popup
    modal: true
    focus: true
    width: Math.min(parent ? parent.width * 0.9 : 460, ScreenTools.defaultFontPixelWidth * 44)
    padding: ScreenTools.defaultFontPixelWidth * 1.5
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    readonly property var _flySettings: QGroundControl.settingsManager.flyViewSettings
    readonly property var _vehicle: QGroundControl.multiVehicleManager.activeVehicle

    function buildAllFactPaths() {
        let list = [
            "localPosition.x", "localPosition.y", "localPosition.z",
            "localPosition.vx", "localPosition.vy", "localPosition.vz"
        ]
        if (!_vehicle) return list

        // Thêm các Fact trực tiếp trên Vehicle
        const rootFacts = _vehicle.factNames
        for (let i = 0; i < rootFacts.length; i++) {
            if (list.indexOf(rootFacts[i]) === -1) list.push(rootFacts[i])
        }

        // Thêm các Fact trong mọi FactGroup (localPosition, vibration, gps, ...)
        const groups = _vehicle.factGroupNames
        for (let g = 0; g < groups.length; g++) {
            const grp = _vehicle.getFactGroup(groups[g])
            if (!grp) continue
            const facts = grp.factNames
            for (let f = 0; f < facts.length; f++) {
                const full = groups[g] + "." + facts[f]
                if (list.indexOf(full) === -1) list.push(full)
            }
        }
        return list
    }

    property var _factModel: []
    onOpened: _factModel = buildAllFactPaths()

    background: Rectangle {
        color: qgcPal.window
        border.color: qgcPal.groupBorder
        border.width: 1
        radius: ScreenTools.defaultFontPixelWidth * 0.5
    }

    contentItem: ColumnLayout {
        spacing: ScreenTools.defaultFontPixelHeight * 0.6

        QGCLabel {
            text: qsTr("Indoor Map Telemetry Axes")
            font.pointSize: ScreenTools.mediumFontPointSize
            font.bold: true
        }

        RowLayout {
            spacing: ScreenTools.defaultFontPixelWidth
            QGCButton {
                text: qsTr("Reset NED (x, y, z)")
                onClicked: {
                    _flySettings.indoorAxisXFact.rawValue = "localPosition.x"
                    _flySettings.indoorAxisYFact.rawValue = "localPosition.y"
                    _flySettings.indoorAxisZFact.rawValue = "localPosition.z"
                    _popup.close()
                }
            }
        }

        GridLayout {
            columns: 2
            columnSpacing: ScreenTools.defaultFontPixelWidth
            rowSpacing: ScreenTools.defaultFontPixelHeight * 0.4
            Layout.fillWidth: true

            QGCLabel { text: qsTr("X Axis:") }
            QGCComboBox {
                Layout.fillWidth: true
                model: _popup._factModel
                currentIndex: Math.max(0, model.indexOf(_flySettings.indoorAxisXFact.rawValue))
                onActivated: (idx) => { _flySettings.indoorAxisXFact.rawValue = model[idx] }
            }

            QGCLabel { text: qsTr("Y Axis:") }
            QGCComboBox {
                Layout.fillWidth: true
                model: _popup._factModel
                currentIndex: Math.max(0, model.indexOf(_flySettings.indoorAxisYFact.rawValue))
                onActivated: (idx) => { _flySettings.indoorAxisYFact.rawValue = model[idx] }
            }

            QGCLabel { text: qsTr("Z Axis:") }
            QGCComboBox {
                Layout.fillWidth: true
                model: _popup._factModel
                currentIndex: Math.max(0, model.indexOf(_flySettings.indoorAxisZFact.rawValue))
                onActivated: (idx) => { _flySettings.indoorAxisZFact.rawValue = model[idx] }
            }
        }

        RowLayout {
            Layout.alignment: Qt.AlignRight
            QGCButton {
                text: qsTr("Close")
                onClicked: _popup.close()
            }
        }
    }
}