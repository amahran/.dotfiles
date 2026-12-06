-- Global workspace numbers: workspace 3 is workspace 3 on whichever monitor it
-- is on, and stays 3 when a monitor is plugged in or unplugged.
--
-- Omarchy's default (default/hypr/monitor-workspaces.lua) gives every monitor
-- its own block of ten and renumbers workspaces on each monitor change. With a
-- dock that is used lid-closed, that renumbering shuffles the workspaces by a
-- slot or more on every undock. This switches it off:
--   - o.workspaces.reconcile does nothing, so plugging/unplugging never
--     renumbers anything (Hyprland just moves the workspaces, keeping ids).
--   - SUPER + 1..0 and friends go to workspace 1..10 directly.
--   - The bar is told every monitor shows block 0, so it labels 1-10 as-is.
--
-- To go back to Omarchy's per-monitor workspaces, remove
-- require("hypr.workspaces") from bindings.lua.

local paths = require("default.hypr.paths")
-- Omarchy 4.6 moved this file into monitors/, where the bar now reads it.
local STATE_FILE = paths.state_home .. "/omarchy/monitors/workspaces"

local ws = o.workspaces

local function action(fn, expression)
  o.bind_expressions[fn] = expression
  return fn
end

-- Monitor hotplug, config reload and Hyprland start all call this.
ws.reconcile = function() end

ws.workspace_id = function(_, slot)
  return slot
end

-- The bar dispatches `o.workspaces.focus(slot, "<connector>")` on click, so
-- this replaces that too.
ws.focus = function(slot)
  return action(function()
    hl.dispatch(hl.dsp.focus({ workspace = tostring(slot) }))
  end, "o.workspaces.focus(" .. slot .. ")")
end

ws.move_window = function(slot, follow)
  return action(function()
    hl.dispatch(hl.dsp.window.move({ workspace = tostring(slot), follow = follow ~= false }))
  end, "o.workspaces.move_window(" .. slot .. (follow == false and ", false" or "") .. ")")
end

ws.move_to_monitor = function(direction)
  return action(function()
    if hl.get_monitor(direction) then
      hl.dispatch(hl.dsp.workspace.move({ monitor = direction }))
    end
  end, "o.workspaces.move_to_monitor(" .. string.format("%q", direction) .. ")")
end

-- Omarchy's bindings captured the old functions when they were made, so bind
-- the keys again with the ones above.
for slot = 1, 10 do
  local key = "code:" .. tostring(slot + 9)
  o.rebind("SUPER + " .. key, "Switch to workspace " .. slot, ws.focus(slot))
  o.rebind("SUPER + SHIFT + " .. key, "Move window to workspace " .. slot, ws.move_window(slot))
  o.rebind("SUPER + SHIFT + ALT + " .. key, "Move window silently to workspace " .. slot, ws.move_window(slot, false))
end

for key, dir in pairs({ LEFT = "l", RIGHT = "r", UP = "u", DOWN = "d" }) do
  local names = { l = "left", r = "right", u = "up", d = "down" }
  o.rebind("SUPER + SHIFT + ALT + " .. key, "Move workspace to " .. names[dir] .. " monitor", ws.move_to_monitor(dir))
end

-- The bar reads connector -> block from this file; block 0 everywhere means
-- each bar shows workspaces 1-10 under their real numbers.
local function write_state(gone)
  local lines = {}
  for _, monitor in ipairs(hl.get_monitors()) do
    if not monitor.is_mirror and monitor.name ~= gone then
      local identity = monitor.description ~= "" and monitor.description or monitor.name
      lines[#lines + 1] = "0\t" .. monitor.name .. "\t" .. (identity or monitor.name)
    end
  end

  -- A config load can run before Hyprland lists any monitor; keep the last
  -- good file rather than blanking it (Omarchy's reconcile does the same).
  if #lines == 0 then
    return
  end

  local file = io.open(STATE_FILE, "w")
  if file then
    file:write(table.concat(lines, "\n") .. "\n")
    file:close()
  end
end

write_state()
hl.on("monitor.added", function()
  write_state()
end)

hl.on("monitor.removed", function(monitor)
  local name = monitor and monitor.name
  hl.timer(function()
    write_state(name)
  end, { type = "oneshot", timeout = 1 })
end)
