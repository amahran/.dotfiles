-- Extra apps at login, each on its own workspace.
--
-- Workspace numbers are global (see workspaces.lua): workspace 3 is 3 on
-- whichever monitor shows it.
--
-- Each app waits until Hyprland has a real monitor. After a shutdown docked
-- with the lid closed, Omarchy's clamshell flag keeps the laptop panel off at
-- the next login, so for a second or two there is no monitor at all, and
-- Hyprland drops any window created then: it never appears
-- (omacom/omarchy#20169). The wait is in the shell, not a Lua event handler,
-- because Omarchy reloads the config while it turns the panel back on, and a
-- reload drops Lua handlers. `exec` keeps the app on the shell's pid, so the
-- workspace rule still matches its window. Gives up waiting after 30 seconds.
local wait_for_monitor = "for i in $(seq 150); do "
  .. "hyprctl monitors -j | jq -e 'any(.[]; .name != \"FALLBACK\")' >/dev/null 2>&1 && break; "
  .. "sleep 0.2; done; exec "

-- Started directly, not through Omarchy's launchers (which detach them), so
-- the workspace rule can match the new window.
local function start(command, workspace)
  if workspace then
    hl.exec_cmd(wait_for_monitor .. command, { workspace = workspace .. " silent" })
  else
    hl.exec_cmd(wait_for_monitor .. command)
  end
end

-- claude-desktop is a launcher script, so match its window class instead.
o.window("^com\\.anthropic\\.Claude$", { workspace = "4 silent" })

hl.on("hyprland.start", function()
  start("google-chrome-stable", 1)
  start("ghostty", 3)
  start("claude-desktop")
  start("folio", 7) -- Omarchy 4.6 replaced Nautilus with Folio
  start(o.launch("bitwarden-desktop"))
end)
