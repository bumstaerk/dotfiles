-- My own Hyprland settings, loaded after Omarchy's defaults and the stock files in
-- ~/.config/hypr. Those stock files are not in this repo, so Omarchy's updates keep
-- them current. `bin/dotfiles link` adds the line in hyprland.lua that loads this.

-- Dictation keys: Super + Ctrl + X toggles, F9 is push-to-talk.
if o.dictation_installed and o.dictation_installed() then
  o.rebind("SUPER + CTRL + X", "Toggle dictation", "omarchy-dictation toggle")
  hl.unbind("F9")
  o.bind_hold("F9", "Start dictation (push-to-talk)", "omarchy-dictation start", "Stop dictation (push-to-talk)", "omarchy-dictation stop")
end

-- Then this machine's own file: machines/laptop.lua or machines/desktop.lua.
-- `bin/dotfiles machine` shows or changes which one is used.
local file = io.open(os.getenv("HOME") .. "/.config/dotfiles/machine", "r")
local machine = file and file:read("l")
if file then file:close() end
if machine and machine:match("^[%w_-]+$") then
  require("default.hypr.require_optional").module("hypr.personal.machines." .. machine)
end
