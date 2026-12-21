import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"
import "../volume"

// Inline Audio output/input drill-down subview inside QuickSettingsMenu.
ColumnLayout {
    id: root
    signal back()
    property bool outOpen: true
    property bool inOpen: false
    property string picker: ""
    spacing: Theme.menuSpacing

    RowLayout {
        Layout.fillWidth: true
        spacing: Math.round(6 * Theme.fontScale)

        CircleIconButton { icon: "chevron-left"; onClicked: root.back() }
        StyledText { Layout.fillWidth: true; text: "Sound Output & Input"; font.weight: Font.Bold }
        StyledText { text: AudioService.backendLabel; dim: true; font.pixelSize: Math.max(9, Theme.menuFontSizeSmall - 1) }
    }

    MenuCard {
        AudioDeviceHeader {
            icon: AudioService.muted ? "speaker-mute" : "speaker"
            title: "Output"
            device: AudioService.deviceName
            devices: AudioService.outputs
            selectable: AudioService.live && AudioService.backend !== "none"
            expanded: root.picker === "output"
            onToggleExpanded: root.picker = root.picker === "output" ? "" : "output"
            onDevicePicked: id => { AudioService.setDefaultOutput(id); root.picker = ""; }
        }
        AudioStreamSection {
            label: "Volume"
            fallbackIcon: "speaker"
            fallbackMuteIcon: "speaker-mute"
            value: AudioService.volume * 100
            streams: AudioService.outputStreams
            expanded: root.outOpen
            onToggleExpanded: root.outOpen = !root.outOpen
            onMoved: v => AudioService.setVolume(v / 100)
            onStreamVolumeMoved: (id, v01) => AudioService.setOutputStreamVolume(id, v01)
            onStreamMuteToggled: id => AudioService.toggleOutputStreamMute(id)
        }
    }

    MenuCard {
        AudioDeviceHeader {
            icon: AudioService.inputMuted ? "mic-mute" : "mic"
            title: "Input"
            device: AudioService.inputName
            devices: AudioService.inputs
            selectable: AudioService.live && AudioService.backend !== "none"
            expanded: root.picker === "input"
            onToggleExpanded: root.picker = root.picker === "input" ? "" : "input"
            onDevicePicked: id => { AudioService.setDefaultInput(id); root.picker = ""; }
        }
        AudioStreamSection {
            enabled: AudioService.inputAvailable
            label: "Mic"
            fallbackIcon: "mic"
            fallbackMuteIcon: "mic-mute"
            value: AudioService.inputVolume * 100
            streams: AudioService.inputStreams
            expanded: root.inOpen
            onToggleExpanded: root.inOpen = !root.inOpen
            onMoved: v => AudioService.setInputVolume(v / 100)
            onStreamVolumeMoved: (id, v01) => AudioService.setInputStreamVolume(id, v01)
            onStreamMuteToggled: id => AudioService.toggleInputStreamMute(id)
        }
    }
}
