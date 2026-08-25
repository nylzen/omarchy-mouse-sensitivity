import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui

Panel {
  id: root
  moduleName: "io.github.nelson.mouse-sensitivity"
  manageIpc: false

  property var anchorItem: null
  property var hostWidget: null
  property real sensitivity: 0
  property bool readRequested: false
  property string statusMessage: ""
  property string activeProfile: "custom"
  property string batteryDeviceName: ""
  property int batteryPercent: -1
  property string batteryState: ""
  readonly property string storagePath: {
    var stateHome = Quickshell.env("XDG_STATE_HOME")
    var basePath = stateHome && stateHome !== ""
      ? stateHome
      : Quickshell.env("HOME") + "/.local/state"
    return basePath + "/omarchy/mouse-sensitivity.json"
  }
  readonly property string displayValue: Number(sensitivity).toFixed(2)
  readonly property string batteryIcon: {
    if (root.batteryState === "charging") return "󰂄"
    if (root.batteryPercent >= 90) return "󰁹"
    if (root.batteryPercent >= 70) return "󰂀"
    if (root.batteryPercent >= 50) return "󰁾"
    if (root.batteryPercent >= 30) return "󰁼"
    if (root.batteryPercent >= 10) return "󰁺"
    return "󰂎"
  }

  FileView {
    id: profileStore
    path: root.storagePath
    watchChanges: true
    onFileChanged: reload()
    onAdapterUpdated: writeAdapter()

    JsonAdapter {
      id: profiles
      property real work: 0
      property real gaming: 0.5
      property real custom: 0
      property string active: "custom"
    }
  }

  Component.onCompleted: root.syncActiveProfile(profiles.active)

  function open(payloadJson) {
    root.controller.show()
    refresh()

    var payload = {}
    try { payload = JSON.parse(payloadJson || "{}") || {} } catch (error) {}
    if (payload.action === "cycle") Qt.callLater(root.cycleProfile)
  }

  function close() {
    root.controller.hide()
  }

  function switchPanel(direction) {
    if (root.bar && typeof root.bar.switchPanelFrom === "function")
      return root.bar.switchPanelFrom(root.hostWidget || root, direction)
    return false
  }

  function refresh() {
    if (!readProcess.running) {
      readRequested = true
      readProcess.running = true
    }
  }

  function setSensitivity(value) {
    var next = Math.max(-1, Math.min(1, Number(value)))
    root.sensitivity = Math.round(next * 20) / 20
    saveProfile(root.activeProfile, root.sensitivity)
    root.statusMessage = "Applying " + root.displayValue + "..."

    // A startup read must never overwrite a value the user just selected.
    root.readRequested = false
    if (readProcess.running) readProcess.running = false

    Quickshell.execDetached(["hyprctl", "eval",
      "hl.config({ input = { sensitivity = " + String(root.sensitivity) + " } })"])
    root.statusMessage = "Applied " + root.displayValue
  }

  function activateProfile(name) {
    root.activeProfile = name
    profiles.active = name
    root.setSensitivity(profileValue(name))
    if (!root.opened) {
      Quickshell.execDetached([
        "omarchy-notification-send",
        "-g", "󰍽",
        "Mouse profile",
        "Switched to " + root.profileLabel(name) + " (" + root.displayValue + ")"
      ])
    }
  }

  function profileLabel(name) {
    if (name === "work") return "Work"
    if (name === "gaming") return "Gaming"
    return "Custom"
  }

  function profileValue(name) {
    if (name === "work") return Number(profiles.work)
    if (name === "gaming") return Number(profiles.gaming)
    return Number(profiles.custom)
  }

  function syncActiveProfile(name) {
    root.activeProfile = name
    root.sensitivity = profileValue(name)
  }

  function saveProfile(name, value) {
    if (name === "work") profiles.work = value
    else if (name === "gaming") profiles.gaming = value
    else profiles.custom = value
  }

  function cycleProfile() {
    var names = ["work", "gaming", "custom"]
    var index = names.indexOf(root.activeProfile)
    root.activateProfile(names[(index + 1) % names.length])
  }

  Process {
    id: readProcess
    command: ["hyprctl", "getoption", "input:sensitivity", "-j"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        if (!root.readRequested) return
        try {
          var result = JSON.parse(text)
          if (result.set === true && result.float !== undefined)
            root.sensitivity = Number(result.float)
        } catch (error) {
          // Keep the last known value if Hyprland returns invalid output.
        }
      }
    }
  }

  Connections {
    target: root
    function onSensitivityChanged() {
      valueField.text = root.displayValue
      slider.value = root.sensitivity
    }
  }

  Connections {
    target: profiles
    function onActiveChanged() {
      root.syncActiveProfile(profiles.active)
    }
    function onWorkChanged() {
      if (root.activeProfile === "work") root.sensitivity = profiles.work
    }
    function onGamingChanged() {
      if (root.activeProfile === "gaming") root.sensitivity = profiles.gaming
    }
    function onCustomChanged() {
      if (root.activeProfile === "custom") root.sensitivity = profiles.custom
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: root.anchorItem
    owner: root.hostWidget || root
    bar: root.bar
    open: root.opened
    focusTarget: keyCatcher
    contentWidth: panel.fittedContentWidth(Style.space(300))
    contentHeight: panel.fittedContentHeight(content.implicitHeight)

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }

      Column {
        id: content
        width: parent.width
        spacing: Style.space(12)

        Text {
          width: parent.width
          text: "Mouse sensitivity"
          color: root.barForeground
          font.family: root.bar ? root.bar.fontFamily : Style.font.family
          font.pixelSize: Style.font.subtitle
          font.bold: true
        }

        Text {
          width: parent.width
          text: "Adjust how fast the pointer moves"
          color: root.barForeground
          opacity: 0.7
          font.family: root.bar ? root.bar.fontFamily : Style.font.family
          font.pixelSize: Style.font.caption
        }

        Text {
          width: parent.width
          visible: root.batteryPercent >= 0
          text: root.batteryDeviceName + "  " + root.batteryIcon + "  " + root.batteryPercent + "%"
          color: root.barForeground
          opacity: 0.8
          font.family: root.bar ? root.bar.fontFamily : Style.font.family
          font.pixelSize: Style.font.bodySmall
          textFormat: Text.PlainText
          horizontalAlignment: Text.AlignLeft
          elide: Text.ElideRight
        }

        Row {
          width: parent.width
          spacing: Style.space(6)

          Button {
            text: root.activeProfile === "work" ? "* Work" : "Work"
            onClicked: root.activateProfile("work")
          }

          Button {
            text: root.activeProfile === "gaming" ? "* Gaming" : "Gaming"
            onClicked: root.activateProfile("gaming")
          }

          Button {
            text: root.activeProfile === "custom" ? "* Custom" : "Custom"
            onClicked: root.activateProfile("custom")
          }
        }

        TextField {
          id: valueField
          width: parent.width
          text: root.displayValue
          color: root.barForeground
          font.family: root.bar ? root.bar.fontFamily : Style.font.family
          font.pixelSize: Style.font.displayLarge
          horizontalAlignment: Text.AlignHCenter
          selectByMouse: true
          placeholderText: "Enter -1.00 to 1.00"
          validator: DoubleValidator {
            bottom: -1
            top: 1
            decimals: 2
            notation: DoubleValidator.StandardNotation
          }
          background: null
          function commitValue() {
            if (acceptableInput) root.setSensitivity(Number(text))
            else text = root.displayValue
          }
          onEditingFinished: commitValue()
          onAccepted: commitValue()
        }

        Text {
          width: parent.width
          text: root.statusMessage
          color: root.barForeground
          opacity: 0.75
          horizontalAlignment: Text.AlignHCenter
          elide: Text.ElideRight
        }

        Slider {
          id: slider
          width: parent.width
          from: -1
          to: 1
          stepSize: 0.05
          value: root.sensitivity
          onMoved: root.setSensitivity(value)
        }

        Row {
          width: parent.width
          spacing: 1

          Button {
            text: "-1.00"
            onClicked: root.setSensitivity(-1)
          }

          Item { width: 35; height: 1 }

          Text {
            text: "0.00 default"
            color: root.barForeground
            opacity: 0.7
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
          }

          Item { width: 35; height: 1 }

          Button {
            text: "1.00"
            onClicked: root.setSensitivity(1)
          }
        }

        Row {
          width: parent.width
          spacing: Style.space(8)

          Button {
            text: "Reset to default"
            onClicked: {
              slider.value = 0
              root.setSensitivity(0)
            }
          }
        }
      }
    }
  }
}
