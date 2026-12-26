import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../components"
import "../volume"

// Sound page inside StartMenu: output & input device pickers, volume sliders, backend picker.
ColumnLayout {
    id: root

    property string expandedPicker: ""
    property bool outStreamsOpen: false
    property bool inStreamsOpen: false
    readonly property var backendIds: ["auto", "pipewire", "pulseaudio"]
    readonly property string speakerIcon: AudioService.muted ? "speaker-mute"
        : AudioService.volume < 0.34 ? "speaker-low" : "speaker"

    function _toggle(which) {
        root.expandedPicker = root.expandedPicker === which ? "" : which;
    }

    spacing: 0

    Flickable {
        Layout.fillWidth: true
        Layout.fillHeight: true
        contentWidth: width
        contentHeight: audioCol.implicitHeight
        interactive: contentHeight > height
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        onContentHeightChanged: contentY = Math.max(0, Math.min(contentY, Math.max(0, contentHeight - height)))

        ColumnLayout {
            id: audioCol
            width: parent.width
            spacing: Theme.joinedGap

            MenuCard {
                groupPos: "top"
                AudioDeviceHeader {
                    icon: root.speakerIcon
                    title: "Output"
                    device: AudioService.deviceName
                    devices: AudioService.outputs
                    selectable: AudioService.live && AudioService.backend !== "none"
                    expanded: root.expandedPicker === "output"
                    onToggleExpanded: root._toggle("output")
                    onDevicePicked: id => { AudioService.setDefaultOutput(id); root.expandedPicker = ""; }
                }

                AudioStreamSection {
                    enabled: !AudioService.live || AudioService.backend !== "none"
                    label: "Volume"
                    fallbackIcon: "speaker"
                    fallbackMuteIcon: "speaker-mute"
                    value: AudioService.volume * 100
                    streams: AudioService.outputStreams
                    expanded: root.outStreamsOpen
                    onToggleExpanded: root.outStreamsOpen = !root.outStreamsOpen
                    onMoved: v => AudioService.setVolume(v / 100)
                    onStreamVolumeMoved: (id, v01) => AudioService.setOutputStreamVolume(id, v01)
                    onStreamMuteToggled: id => AudioService.toggleOutputStreamMute(id)
                }

                MenuButton {
                    Layout.fillWidth: true
                    enabled: !AudioService.live || AudioService.backend !== "none"
                    icon: AudioService.muted ? "speaker" : "speaker-mute"
                    text: AudioService.muted ? "Unmute output" : "Mute output"
                    highlighted: AudioService.muted
                    onClicked: AudioService.toggleMute()
                }
            }

            MenuCard {
                groupPos: "middle"
                AudioDeviceHeader {
                    icon: AudioService.inputMuted ? "mic-mute" : "mic"
                    title: "Input"
                    device: AudioService.inputName
                    devices: AudioService.inputs
                    selectable: AudioService.live && AudioService.backend !== "none"
                    expanded: root.expandedPicker === "input"
                    onToggleExpanded: root._toggle("input")
                    onDevicePicked: id => { AudioService.setDefaultInput(id); root.expandedPicker = ""; }
                }

                AudioStreamSection {
                    enabled: !AudioService.live || (AudioService.backend !== "none" && AudioService.inputAvailable)
                    label: "Microphone"
                    fallbackIcon: "mic"
                    fallbackMuteIcon: "mic-mute"
                    value: AudioService.inputVolume * 100
                    streams: AudioService.inputStreams
                    expanded: root.inStreamsOpen
                    onToggleExpanded: root.inStreamsOpen = !root.inStreamsOpen
                    onMoved: v => AudioService.setInputVolume(v / 100)
                    onStreamVolumeMoved: (id, v01) => AudioService.setInputStreamVolume(id, v01)
                    onStreamMuteToggled: id => AudioService.toggleInputStreamMute(id)
                }

                MenuButton {
                    Layout.fillWidth: true
                    enabled: !AudioService.live || (AudioService.backend !== "none" && AudioService.inputAvailable)
                    icon: AudioService.inputMuted ? "mic" : "mic-mute"
                    text: AudioService.inputMuted ? "Unmute microphone" : "Mute microphone"
                    highlighted: AudioService.inputMuted
                    onClicked: AudioService.toggleInputMute()
                }
            }

            MenuCard {
                groupPos: "bottom"
                SectionHeader { text: "Audio backend" }

                TabStrip {
                    enabled: AudioService.live
                    opacity: enabled ? 1.0 : 0.5
                    model: ["Auto", "PipeWire", "PulseAudio"]
                    currentIndex: Math.max(0, root.backendIds.indexOf(ConfigService.options.audioBackend))
                    onSelected: index => AudioService.setBackend(root.backendIds[index])
                }
            }
        }
    }
}
