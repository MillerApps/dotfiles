-- Paneru Lua config (authoritative when this file exists)
-- Mirrors paneru.toml settings and adds: auto-fullwidth when only one
-- managed tiled window remains in the current virtual workspace.

paneru.setup {
  options = {
    focus_follows_mouse = true,
    mouse_follows_focus = true,
    horizontal_mouse_warp = 1,
  },

  padding = {
    top = 10,
    bottom = 10,
    left = 10,
    right = 10,
  },

  bindings = {
    ["window fullwidth"] = "alt + ctrl + shift - f",

    ["window focus west"] = "alt + ctrl - h",
    ["window focus south"] = "alt + ctrl - j",
    ["window focus north"] = "alt + ctrl - k",
    ["window focus east"] = "alt + ctrl - l",

    ["window swap west"] = "alt + ctrl + shift - h",
    ["window swap south"] = "alt + ctrl + shift - j",
    ["window swap north"] = "alt + ctrl + shift - k",
    ["window swap east"] = "alt + ctrl + shift - l",

    ["window step shrink"] = "alt + ctrl + shift - minus",
    ["window step grow"] = "alt + ctrl + shift - equal",

    ["window virtualnum 1"] = "alt + ctrl - 1",
    ["window virtualnum 2"] = "alt + ctrl - 2",
    ["window virtualnum 3"] = "alt + ctrl - 3",
    ["window virtualnum 4"] = "alt + ctrl - a",
    ["window virtualnum 5"] = "alt + ctrl - b",

    ["window virtualmovenum 1"] = "alt + ctrl + shift - 1",
    ["window virtualmovenum 2"] = "alt + ctrl + shift - 2",
    ["window virtualmovenum 3"] = "alt + ctrl + shift - 3",
    ["window virtualmovenum 4"] = "alt + ctrl + shift - a",
    ["window virtualmovenum 5"] = "alt + ctrl + shift - b",

    ["window manage"] = "alt + ctrl - f",
    ["window stack"] = "alt + ctrl + shift - semicolon",
    ["window tabbeddisplay"] = "alt + ctrl - comma",
    ["overview"] = "alt + ctrl - slash",
    ["window virtual north"] = "alt + ctrl - tab",
    ["window nextdisplay"] = "alt + ctrl + shift - tab",
  },

  windows = {
    zen_pip = {
      bundle_id = "app.zen-browser.zen",
      title = "Picture-in-Picture",
      floating = true,
    },
    signal = {
      bundle_id = "org.whispersystems.signal-desktop",
      title = ".*",
      floating = true,
    },
    telegram = {
      bundle_id = "ru.keepcoder.Telegram",
      title = ".*",
      floating = true,
    },
    finder = {
      bundle_id = "com.apple.finder",
      title = ".*",
      floating = true,
    },
    system_settings = {
      bundle_id = "com.apple.systempreferences",
      title = ".*",
      floating = true,
    },
    ghostty = {
      bundle_id = "com.mitchellh.ghostty",
      title = ".*",
    },
  },
}

paneru.bind("alt + ctrl - backslash", function(ws)
  local columns = ws:columns()
  for _, column in ipairs(columns) do
    ws = ws:width(column[1], 1 / #columns)
  end
  return ws
end)

local function ensure_single_window_fullwidth(_, ws)
  local current_ws = ws:current()
  if not current_ws then
    return
  end

  local windows = ws:workspace_windows(current_ws) or {}
  local managed_tiled = {}
  for _, win in ipairs(windows) do
    if win.managed and not win.floating then
      table.insert(managed_tiled, win)
    end
  end

  if #managed_tiled ~= 1 then
    return
  end

  local win = managed_tiled[1]
  local display = ws:display_of(win.id)
  if not display or not display.width or display.width <= 0 then
    return
  end

  local win_width = (win.frame and win.frame.width) or 0
  local ratio = win_width / display.width
  if ratio >= 0.98 then
    return
  end

  return ws:width(win.id, 1.0):focus(win.id)
end

paneru.on("window_spawned", ensure_single_window_fullwidth)
paneru.on("window_destroyed", ensure_single_window_fullwidth)
paneru.on("window_moved", ensure_single_window_fullwidth)
paneru.on("space_changed", ensure_single_window_fullwidth)

