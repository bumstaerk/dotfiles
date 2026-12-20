import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Runs ~/code/ha-logbar/ha-logbar.ts and shows its JSON lines
// ({ text, tooltip, class }, Waybar format) in the bar.
BarWidget {
  id: root
  moduleName: "bumstaerk.ha-logs"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property string home: Quickshell.env("HOME")
  readonly property string nodeBin: home + "/.local/share/mise/installs/node/latest/bin/node"
  readonly property string script: home + "/code/ha-logbar/ha-logbar.ts"

  property string label: "\u{F07D0}"
  property string tip: ""
  property string status: "offline"

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // The script escapes for Pango; the bar tooltip is plain text.
  function unpango(s) {
    return String(s).replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&amp;/g, "&")
  }

  function apply(line) {
    var o
    try { o = JSON.parse(line) } catch (e) { return }
    root.label = String(o.text || "\u{F07D0}").slice(0, 32)
    root.tip = root.unpango(o.tooltip || "").slice(0, 4000)
    root.status = String(o["class"] || "ok")
  }

  opacity: status === "offline" ? 0.4 : 1

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.label
    centerFigures: false
    foreground: root.status === "warning" ? Commons.Color.warning
      : (root.status === "error" || root.status === "critical") ? Commons.Color.urgent
      : (root.bar ? root.bar.barForeground : Commons.Color.foreground)
    tooltipText: (proc.running ? root.tip : strings.t("tooltip.notRunning")) + "\n\n" + strings.t("hint")
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) {
        root.bar.run("xdg-terminal-exec tail -n 200 -f ~/.cache/ha-logbar/ha.log")
      } else if (proc.running) {
        proc.signal(10) // SIGUSR1: mark as seen
      }
    }
  }

  Process {
    id: proc
    command: ["env", "-u", "MALLOC_CONF", root.nodeBin, root.script]
    running: true
    stdout: SplitParser {
      onRead: function(line) { root.apply(line) }
    }
    onExited: function(exitCode, exitStatus) {
      root.status = "offline"
      restart.restart()
    }
  }

  Timer {
    id: restart
    interval: 5000
    repeat: false
    onTriggered: proc.running = true
  }
}
