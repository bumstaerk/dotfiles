-- Desktop (NVIDIA RTX 2060, two 1920x1080 monitors: main 140+ Hz, side 60 Hz).
-- Omarchy sets the NVIDIA environment itself, so there is nothing for it here.
--
-- "highrr" runs each monitor at the highest refresh rate it offers, at 1x, placed next
-- to each other automatically. Set which side the second one is on in Omarchy's monitor
-- panel in the top bar: it saves that per monitor and wins over the rules here.
hl.env("GDK_SCALE", "1")
hl.monitor({ output = "", mode = "highrr", position = "auto", scale = 1 })

-- PLACEHOLDER: to keep the layout in this repo instead, fill in the descriptions from
-- `hyprctl monitors all`, uncomment these, and don't arrange the monitors in the panel.
-- hl.monitor({ output = "desc:MAIN MONITOR", mode = "highrr", position = "0x0", scale = 1 })
-- hl.monitor({ output = "desc:SIDE MONITOR", mode = "highrr", position = "1920x0", scale = 1 }) -- right; "-1920x0" = left
