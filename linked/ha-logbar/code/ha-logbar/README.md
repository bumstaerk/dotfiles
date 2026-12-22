# ha-logbar

Home Assistant `system_log` feed for the status bar, with desktop toasts.

One long-running Node process (TypeScript, no dependencies, Node >= 22.18 for
type stripping). It connects to `<url>/api/websocket`, subscribes to
`system_log_event`, and prints one JSON object per line on stdout:
`{ "text", "tooltip", "class" }` (Waybar `return-type: json` format).
Debug output goes to stderr.

## Setup

1. Home Assistant `configuration.yaml` must have the following, followed by an HA restart:
   ```yaml
   system_log:
     fire_event: true
   ```
2. Create a long-lived access token in HA (Profile → Security) and put it in
   `~/.config/ha-logbar/config.json` (mode 600; start from `config.example.json`):
   ```json
   {
     "url": "http://homeassistant.local:8123",
     "token": "…",
     "minToastLevel": "WARNING",
     "ignore": [],
     "tooltipLines": 10
   }
   ```
   The config is re-read on every reconnect.

   To change only the address, use the address field in the widget's panel, or run
   `node ha-logbar.ts --set-url 192.168.1.10:8123`. That rewrites `url` and keeps the token
   and every other key.

## Behaviour

- `ignore`: an entry is skipped if any substring matches the logger name or the message.
- Every entry is appended to `~/.cache/ha-logbar/ha.log` (`HH:MM:SS LEVEL [logger] message`, followed by the exception).
- Text: `󰟐` plus the unseen count. Class: `offline`, `ok`, or the lowercased worst unseen level (`warning`, `error`, `critical`).
- Toasts go through `notify-send -a "Home Assistant"` for levels at or above `minToastLevel`. ERROR and above are sent as critical.
- `SIGUSR1` marks everything as seen. Signal the node process only:
  `pkill -USR1 -f '^node .*ha-logbar\.ts'`. A bare `-f ha-logbar.ts` also matches
  an editor or shell that has the filename on its command line, and SIGUSR1 kills those processes.
- Reconnects with exponential backoff (max 30s), and sends a ping every 30s to detect dead connections.

## In the Omarchy bar

The `bumstaerk.ha-logs` shell plugin (`linked/omarchy-plugins/` in the dotfiles repo) runs this
script, colours the icon from the theme (yellow for warnings, red for errors, dimmed when
offline), and restarts the script 5s after it exits. Left-click opens a panel with the recent
entries, "Mark as seen" and "Open log" buttons, and an address field: type a new Home Assistant
address, press Enter or Save, and it reconnects. Middle-click marks entries as seen by sending
SIGUSR1 to its own child process. Right-click opens the log in a terminal.

This folder is stow-linked from `~/dotfiles/linked/ha-logbar/code/ha-logbar`.

## Run by hand

```sh
node ~/code/ha-logbar/ha-logbar.ts
```

View the log with `tail -n 200 -f ~/.cache/ha-logbar/ha.log`.
