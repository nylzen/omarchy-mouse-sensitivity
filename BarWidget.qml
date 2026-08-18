import QtQuick
import Quickshell
import Quickshell.Io
import qs.Ui

BarWidget {
  id: root
  moduleName: "io.github.nelson.mouse-sensitivity"
  property string batteryDeviceName: ""
  property int batteryPercent: -1
  property string batteryState: ""
  readonly property string batteryIcon: {
    if (root.batteryState === "charging") return "󰂄"
    if (root.batteryPercent >= 90) return "󰁹"
    if (root.batteryPercent >= 70) return "󰂀"
    if (root.batteryPercent >= 50) return "󰁾"
    if (root.batteryPercent >= 30) return "󰁼"
    if (root.batteryPercent >= 10) return "󰁺"
    return "󰂎"
  }
  function tooltipText(value) {
    return String(value || "")
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;")
  }

  function refreshBattery() {
    if (!batteryProcess.running) batteryProcess.running = true
  }
  readonly property bool opened: panelLoader.item
    ? panelLoader.item.opened === true
    : false
  readonly property bool popoutSwitchClosing: panelLoader.item
    ? panelLoader.item.popoutSwitchClosing === true
    : false

  function open(payload) {
    if (panelLoader.item) panelLoader.item.open(payload)
  }

  function close() {
    if (panelLoader.item) panelLoader.item.close()
  }

  function toggle() {
    if (panelLoader.item) panelLoader.item.toggle()
  }

  function closeForPopoutSwitch() {
    if (panelLoader.item) panelLoader.item.closeForPopoutSwitch()
  }

  function cycleProfile() {
    if (panelLoader.item) panelLoader.item.cycleProfile()
  }

  function injectPanel() {
    if (!panelLoader.item) return
    panelLoader.item.bar = root.bar
    panelLoader.item.anchorItem = button
    panelLoader.item.hostWidget = root
    panelLoader.item.batteryDeviceName = root.batteryDeviceName
    panelLoader.item.batteryPercent = root.batteryPercent
    panelLoader.item.batteryState = root.batteryState
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  onBarChanged: injectPanel()
  onBatteryDeviceNameChanged: injectPanel()
  onBatteryPercentChanged: injectPanel()
  onBatteryStateChanged: injectPanel()

  Component.onCompleted: refreshBattery()

  Timer {
    interval: 60000
    running: true
    repeat: true
    onTriggered: root.refreshBattery()
  }

  Process {
    id: batteryProcess
    command: ["bash", "-lc",
      "for device in $(upower -e 2>/dev/null); do " +
      "printf '\\nDEVICE=%s\\n' \"$device\"; upower -i \"$device\" 2>/dev/null; " +
      "done"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var selectedName = ""
        var selectedPercent = -1
        var selectedState = ""
        var devices = String(text || "").split("\nDEVICE=")

        for (var i = 0; i < devices.length; i++) {
          var device = devices[i]
          if (!/\n\s+mouse\s*\n/.test(device))
            continue

          var model = device.match(/\n\s*model:\s*(.+)/)
          var percentage = device.match(/\n\s*percentage:\s*([0-9]+)%/)
          var state = device.match(/\n\s*state:\s*(.+)/)
          if (!model || !percentage) continue

          selectedName = String(model[1]).trim()
          selectedPercent = Number(percentage[1])
          selectedState = state ? String(state[1]).trim() : ""
          break
        }

        root.batteryDeviceName = selectedName
        root.batteryPercent = selectedPercent
        root.batteryState = selectedState
      }
    }
  }

  Loader {
    id: panelLoader
    active: true
    source: Qt.resolvedUrl("Panel.qml")
    visible: false
    onLoaded: {
      root.injectPanel()
      Qt.callLater(root.injectPanel)
    }
  }

  IpcHandler {
    target: "io.github.nelson.mouse-sensitivity.bar"

    function open(): void { root.open() }
    function toggle(): void { root.toggle() }
    function cycle(): void { root.cycleProfile() }
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰍽"
    tooltipText: root.batteryPercent >= 0
      ? root.tooltipText(root.batteryDeviceName) + " battery: " + root.batteryPercent + "%"
      : "Mouse sensitivity"
    onPressed: function(buttonCode) {
      if (buttonCode === Qt.LeftButton) root.toggle()
    }
  }
}
