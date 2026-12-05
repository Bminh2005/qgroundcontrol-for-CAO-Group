import QGroundControl
import QGroundControl.Controls

ToolStripAction {
    property var _indoorSetting: QGroundControl.settingsManager.flyViewSettings.indoorMapMode

    text:       _indoorSetting.rawValue ? qsTr("GPS Map") : qsTr("Indoor Map")
    iconSource: "/qmlimages/MapType.svg"
    checked:    _indoorSetting.rawValue
    onTriggered: _indoorSetting.rawValue = !_indoorSetting.rawValue
}