import QtQuick
import Quickshell
import Quickshell.Io
import qs.Ui

  BarWidget {
  id: root
  moduleName: "io.github.nelson.mouse-sensitivity"
  readonly property bool ipcOwner: root.bar && Quickshell.screens.length > 0
    ? root.bar.screen === Quickshell.screens[0]
    : false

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
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  onBarChanged: injectPanel()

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

  Loader {
    active: root.ipcOwner
    sourceComponent: Component {
      IpcHandler {
        target: "io.github.nelson.mouse-sensitivity.bar"

        function open(): void { root.open() }
        function toggle(): void { root.toggle() }
        function cycle(): void { root.cycleProfile() }
      }
    }
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰍽"
    tooltipText: "Mouse sensitivity"
    onPressed: function(buttonCode) {
      if (buttonCode === Qt.LeftButton) root.toggle()
    }
  }
}
