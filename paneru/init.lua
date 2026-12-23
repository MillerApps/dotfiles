-- Paneru Lua config (authoritative when this file exists)
-- Equalize tiled columns when the layout changes, then scroll beyond the limit.
local max_visible_columns = 3

paneru.setup {
  options = {
    focus_follows_mouse = true,
    mouse_follows_focus = true,
    -- Keep Studio topmost for Synergy. In macOS, share 8 points of its left
    -- edge with LG and 7 of its right edge with Sidecar at the bottom corners.
    -- Sidecar then starts lowest and stays out of horizontal mouse warping.
    horizontal_mouse_warp = 1,
    horizontal_mouse_warp_lowest_below = true,
  },

  -- Clamp the strip to the viewport after a resize or a swipe.
  swipe = {
    continuous = false,
  },

  padding = {
    top = 10,
    bottom = 10,
    left = 10,
    right = 10,
  },

  decorations = {
    active = {
      border = {
        enabled = false, -- Paneru 0.6.1 can leave stale borders after windows close.
        color = "#FAB387", -- Catppuccin Mocha Peach
        width = 5,
      },
    },
    menu = {
      enabled = true,
      colors = { "#FAB387" },
      descriptor = {
        style = "hidden",
      },
      indicator = {
        style = "multi",
        format = "unicode",
        active_character = "●",
        inactive_character = "○",
        font_size = 15.0,
      },
    },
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
    messages = {
      bundle_id = "com.apple.MobileSMS",
      title = ".*",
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

local function equalize(ws, columns)
  if #columns == 0 then
    return
  end
  local ratio = 1 / math.min(#columns, max_visible_columns)
  -- Target the focused stack member for native viewport adjustment. Let
  -- Paneru choose focus on open/close; this snapshot may still name the opener.
  local focused = ws:focused()
  for _, column in ipairs(columns) do
    local target = column[1]
    for _, id in ipairs(column) do
      if id == focused then
        target = id
        break
      end
    end
    ws = ws:width(target, ratio)
  end
  return ws
end

paneru.bind("alt + ctrl - backslash", function(ws)
  return equalize(ws, ws:columns())
end)

-- Ignore focus, geometry and ordering changes so manual widths survive them.
local layouts = {}

local function equalize_on_change(_, ws)
  local workspace = ws:current()
  if not workspace then
    return
  end

  local key
  for _, display in ipairs(ws:displays()) do
    if display.active then
      key = display.id .. ":" .. workspace
      break
    end
  end
  if not key then
    return
  end

  local columns = ws:columns()
  local groups = {}
  for i, column in ipairs(columns) do
    table.sort(column)
    groups[i] = table.concat(column, ",")
  end
  table.sort(groups)
  local layout = table.concat(groups, "|")
  if layouts[key] == layout then
    return
  end
  layouts[key] = layout
  return equalize(ws, columns)
end

paneru.on("window_spawned", equalize_on_change)
paneru.on("window_destroyed", equalize_on_change)
paneru.on("window_moved", equalize_on_change)
paneru.on("window_focused", equalize_on_change)
paneru.on("space_changed", equalize_on_change)

