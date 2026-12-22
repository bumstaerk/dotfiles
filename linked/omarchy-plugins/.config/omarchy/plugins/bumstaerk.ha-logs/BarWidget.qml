import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Runs ~/code/ha-logbar/ha-logbar.ts and shows its JSON lines
// ({ text, tooltip, class, url }, Waybar format) in the bar.
// Left-click opens a panel with the recent entries, actions, and the
// Home Assistant address; middle-click marks as seen; right-click opens the log.
BarWidget {
  id: root
  moduleName: "bumstaerk.ha-logs"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property string home: Quickshell.env("HOME")
  readonly property string nodeBin: home + "/.local/share/mise/installs/node/latest/bin/node"
  readonly property string script: home + "/code/ha-logbar/ha-logbar.ts"

  property string label: "\u{F07D0}"
  property string summary: ""
  property var entries: []
  property string status: "offline"
  property string url: ""

  property bool opened: false
  property string saveMessage: ""
  property bool saveFailed: false
  property bool reconnectNow: false

  readonly property bool hasUnseen: status !== "ok" && status !== "offline"

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }


  function open() {
    root.saveMessage = ""
    urlField.text = root.url
    root.opened = true
  }
  function close() { root.opened = false }
  function toggle() { if (root.opened) root.close(); else root.open() }

  // The script escapes for Pango; the panel shows plain text.
  function unpango(s) {
    return String(s).replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&amp;/g, "&")
  }

  function apply(line) {
    var o
    try { o = JSON.parse(line) } catch (e) { return }
    root.label = String(o.text || "\u{F07D0}").slice(0, 32)
    root.status = String(o["class"] || "ok")
    if (o.url) root.url = String(o.url).slice(0, 300)
    // tooltip = "<summary>\n\n<one entry per line>"
    var tip = root.unpango(o.tooltip || "").slice(0, 4000)
    var cut = tip.indexOf("\n\n")
    root.summary = cut < 0 ? tip : tip.slice(0, cut)
    var body = cut < 0 ? "" : tip.slice(cut + 2)
    root.entries = body && body !== "(no log entries yet)" ? body.split("\n").slice(0, 20) : []
  }

  function markSeen() { if (proc.running) proc.signal(10) } // SIGUSR1
  function openLog() { root.bar.run("xdg-terminal-exec tail -n 200 -f ~/.cache/ha-logbar/ha.log") }

  function saveUrl() {
    var value = urlField.text.trim()
    if (setUrl.running) return
    if (value === root.url) { root.saveMessage = ""; return }
    root.saveMessage = ""
    setUrl.command = ["env", "-u", "MALLOC_CONF", root.nodeBin, root.script, "--set-url", value]
    setUrl.running = true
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
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) root.openLog()
      else if (mouseButton === Qt.MiddleButton) root.markSeen()
      else root.toggle()
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: keys
    contentWidth: panel.fittedContentWidth(Style.space(460))
    contentHeight: panel.fittedContentHeight(column.implicitHeight)

    Item {
      id: keys
      anchors.fill: parent
      focus: true
      Keys.onEscapePressed: root.close()

      Column {
        id: column
        width: parent.width
        spacing: Style.space(10)

        Column {
          width: parent.width
          spacing: Style.space(2)
          Text {
            textFormat: Text.PlainText
            text: "Home Assistant"
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.subtitle
            font.bold: true
          }
          Text {
            width: parent.width
            textFormat: Text.PlainText
            text: proc.running ? root.summary.replace(/^Home Assistant: /, "") : strings.t("notRunning")
            color: Commons.Color.popups.text
            opacity: 0.7
            elide: Text.ElideRight
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
          }
        }

        PanelSeparator { width: parent.width }

        Text {
          visible: root.entries.length === 0
          textFormat: Text.PlainText
          text: strings.t("noEntries")
          color: Commons.Color.popups.text
          opacity: 0.6
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }

        Column {
          width: parent.width
          spacing: Style.space(4)
          visible: root.entries.length > 0
          Repeater {
            model: root.entries
            Text {
              required property string modelData
              width: parent.width
              textFormat: Text.PlainText
              text: modelData
              wrapMode: Text.WrapAnywhere
              maximumLineCount: 3
              elide: Text.ElideRight
              color: modelData.indexOf(" ERROR ") >= 0 || modelData.indexOf(" CRITICAL ") >= 0 ? Commons.Color.urgent
                : modelData.indexOf(" WARNING ") >= 0 ? Commons.Color.warning
                : Commons.Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }
          }
        }

        Row {
          spacing: Style.space(6)
          Button {
            text: strings.t("markSeen")
            bordered: true
            enabled: root.hasUnseen && proc.running
            opacity: enabled ? 1 : 0.5
            onClicked: root.markSeen()
          }
          Button {
            text: strings.t("openLog")
            bordered: true
            onClicked: { root.openLog(); root.close() }
          }
        }

        PanelSeparator { width: parent.width }

        Text {
          textFormat: Text.PlainText
          text: strings.t("address")
          color: Commons.Color.popups.text
          opacity: 0.7
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }

        Row {
          width: parent.width
          spacing: Style.space(6)
          TextField {
            id: urlField
            width: parent.width - saveButton.width - parent.spacing
            placeholderText: "http://192.168.1.10:8123"
            onAccepted: root.saveUrl()
          }
          Button {
            id: saveButton
            anchors.verticalCenter: urlField.verticalCenter
            text: setUrl.running ? strings.t("saving") : strings.t("save")
            bordered: true
            enabled: !setUrl.running && urlField.text.trim() !== "" && urlField.text.trim() !== root.url
            opacity: enabled ? 1 : 0.5
            onClicked: root.saveUrl()
          }
        }

        Text {
          visible: root.saveMessage !== ""
          width: parent.width
          textFormat: Text.PlainText
          text: root.saveMessage
          wrapMode: Text.Wrap
          color: root.saveFailed ? Commons.Color.urgent : Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
        }
      }
    }
  }

  // Saves the address with `ha-logbar.ts --set-url` (which keeps the token),
  // then restarts the feed so it connects to the new address.
  Process {
    id: setUrl
    stdout: StdioCollector { id: setUrlOut }
    stderr: StdioCollector { id: setUrlErr }
    onExited: function(exitCode, exitStatus) {
      if (exitCode === 0) {
        var saved = setUrlOut.text.trim().slice(0, 300)
        root.url = saved
        urlField.text = saved
        root.saveFailed = false
        root.saveMessage = strings.t("saved").arg(saved)
        if (proc.running) {
          root.reconnectNow = true
          proc.signal(15) // SIGTERM: restart and read the new address
        }
      } else {
        root.saveFailed = true
        root.saveMessage = (setUrlErr.text.split("\n").filter(function(l) {
          return l && l.indexOf("ExperimentalWarning") < 0 && l.indexOf("--trace-warnings") < 0
        })[0] || strings.t("saveFailed")).slice(0, 300)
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
      if (root.reconnectNow) {
        root.reconnectNow = false
        proc.running = true
      } else {
        restart.restart()
      }
    }
  }

  Timer {
    id: restart
    interval: 5000
    repeat: false
    onTriggered: proc.running = true
  }
}
