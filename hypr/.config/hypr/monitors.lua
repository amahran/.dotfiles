-- Scale, resolution and arrangement are set from the monitor panel in the top
-- bar, as are refresh rate and rotation, and saved for each monitor in
-- ~/.local/state/omarchy/monitors/settings. This file is for what the panel
-- doesn't cover, and it loads after Omarchy's defaults. A choice made in the
-- panel still wins for that monitor, unless the panel's choices are switched
-- off below.
--
-- See https://wiki.hypr.land/Configuring/Basics/Monitors/
-- List current monitors and supported resolutions with: hyprctl monitors all

-- Ignore the monitor panel's saved choices, so this file alone sets every
-- monitor, such as to keep the same setup in your dotfiles across machines.
-- The panel's changes then last only until Hyprland reloads. With the panel
-- off, match a monitor by its description rather than the port it's in:
-- hl.monitor({ output = "desc:Dell Inc. DELL U2723QE", mode = "preferred", position = "auto", scale = 1.5 })
-- omarchy_monitor_panel_settings = false

-- Scale every monitor without a choice of its own (Omarchy picks "auto").
-- hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1.6 })

-- GTK and XWayland scale, a whole number (Omarchy sets 2 until a scale is
-- chosen in the panel, then follows the lowest monitor scale).
-- hl.env("GDK_SCALE", "1")

-- Keep a monitor off, such as the phantom output an Apple 6K XDR can show.
-- hl.monitor({ output = "DP-3", disabled = true })

-- Run a mode the panel doesn't offer: a resolution below 1080p or of another
-- shape, a fast rate at a resolution other than the current one, or a scale
-- outside its presets.
-- hl.monitor({ output = "DP-2", mode = "2560x1440@144", position = "auto", scale = 1.5 })

-- 10-bit color.
-- hl.monitor({ output = "DP-2", mode = "preferred", position = "auto", scale = 1, bitdepth = 10 })

-- Variable refresh rate (0 = off, 1 = always, 2 = fullscreen only, 3 = fullscreen games/video).
-- hl.config({ misc = { vrr = 2 } })

-- Personal setup -------------------------------------------------------------
--
-- Kept here so it travels with the dotfiles. The panel and the scaling hotkey
-- (SUPER + /) never edit this file: they save to the state file above, and a
-- choice saved there wins for that monitor until it is cleared from it.

-- Whole-number GTK/XWayland scale, instead of Omarchy's guess from the panel.
hl.env("GDK_SCALE", "1")

-- Fallback for any monitor not listed below: Hyprland picks the scale
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })

-- Laptop panel (Dell Precision)
hl.monitor({ output = "eDP-1", mode = "preferred", position = "auto-left", scale = 1.25 })

-- External monitors, matched by make/model/serial instead of the DP-n
-- connector: the dock's MST hub hands DP-n names out at connect time, so they
-- change between boots. This is the same identity the panel saves its
-- choices under.
--
-- To add one: plug it in, then copy its description
--   hyprctl monitors -j | jq -r '.[] | "\(.name)  \(.description)  \(.width)x\(.height)"'
-- (or the `description:` line of plain `hyprctl monitors`) into the table
-- below with the scale you want. Changes apply on save.
local known_monitors = {
	["Dell Inc. DELL U2724D F5BS4Z3"] = 1.25, -- 27" 1440p
	["Acer Technologies XB323QK"] = 1.5, -- 32" 2160p
}

for description, scale in pairs(known_monitors) do
	hl.monitor({ output = "desc:" .. description, mode = "preferred", position = "auto", scale = scale })
end
