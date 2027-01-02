-- Paneru Lua config (authoritative when this file exists)
-- Equalize tiled columns when the layout changes, then scroll beyond the limit.
local max_visible_columns = 3

paneru.setup {
  options = {
    focus_follows_mouse = true,
    mouse_follows_focus = true,
    -- Keep Studio topmost for Synergy, sharing 8 points of its left edge
    -- with LG. Center Sidecar below LG, clear of both bottom-right corners
    -- where Paneru parks hidden windows. Only Studio and LG warp horizontally.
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

  -- Display shortcuts live below: Tab and Shift+A/B/C need live display IDs.
  bindings = {
    ["window fullwidth"] = "alt + ctrl + shift - f",

    -- H/L move between columns, J/K within a stack. Add Shift to swap.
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

    -- Virtual workspaces on the active display.
    ["window virtualnum 1"] = "alt + ctrl - 1",
    ["window virtualnum 2"] = "alt + ctrl - 2",
    ["window virtualnum 3"] = "alt + ctrl - 3",

    ["window virtualmovenum 1"] = "alt + ctrl + shift - 1",
    ["window virtualmovenum 2"] = "alt + ctrl + shift - 2",
    ["window virtualmovenum 3"] = "alt + ctrl + shift - 3",

    ["window manage"] = "alt + ctrl - f",
    -- Stack onto the left column; unstack into a new column on the right.
    -- Comma shows one member at a time without breaking up the stack.
    ["window stack"] = "alt + ctrl + shift - semicolon",
    ["window unstack"] = "alt + ctrl - semicolon",
    ["window tabbeddisplay"] = "alt + ctrl - comma",
    ["overview"] = "alt + ctrl - slash",
  },

  -- Keep chat and utility windows out of the scrolling columns. Only Zen's
  -- picture-in-picture window floats; regular browser windows still tile.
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

-- An empty or floating-only display can have the pointer without Paneru focus.
local ffi = require("ffi")
ffi.cdef[[
  typedef struct { double x, y; } PaneruPoint;
  void *CGEventCreate(void *source);
  PaneruPoint CGEventGetLocation(void *event);
  int CGWarpMouseCursorPosition(PaneruPoint point);
  double CFAbsoluteTimeGetCurrent(void);
  const void *CFStringCreateWithCString(const void *allocator, const char *text, unsigned int encoding);
  unsigned char CFPreferencesAppSynchronize(const void *app);
  unsigned char CFPreferencesGetAppBooleanValue(const void *key, const void *app, unsigned char *valid);
  const void *CFPreferencesCopyAppValue(const void *key, const void *app);
  unsigned char CFEqual(const void *a, const void *b);
  void CFRelease(const void *object);
]]
local function pointer_position()
  local event = ffi.C.CGEventCreate(nil)
  if event == nil then
    return
  end
  local point = ffi.C.CGEventGetLocation(event)
  ffi.C.CFRelease(event)
  return point
end

-- Match by arrangement because macOS display IDs can change on reconnect.
local function display_key(d)
  if d.x == 0 then
    return "a" -- Studio (primary)
  elseif d.x + d.width == 0 then
    return "b" -- LG touches Studio's left edge
  elseif d.x + d.width < 0 then
    return "c" -- Sidecar centered below LG
  end
end

for _, key in ipairs({ "a", "b", "c" }) do
  paneru.bind("alt + ctrl + shift - " .. key, function(ws)
    for _, display in ipairs(ws:displays()) do
      if display_key(display) == key and not display.active then
        paneru.run("window displaymove " .. display.id)
        return
      end
    end
  end)
end

-- Read the current Dock setting on entry so Cmd+Option+D needs no reload.
local function preference_string(text)
  local utf8 = 0x08000100
  return ffi.gc(ffi.C.CFStringCreateWithCString(nil, text, utf8), ffi.C.CFRelease)
end
local dock_app = preference_string("com.apple.dock")
local autohide_key = preference_string("autohide")
local function dock_autohides()
  ffi.C.CFPreferencesAppSynchronize(dock_app)
  return ffi.C.CFPreferencesGetAppBooleanValue(autohide_key, dock_app, nil) ~= 0
end

-- Let a hidden Dock appear before crossing to Sidecar. At the screen edge macOS
-- clamps y, so a continued push sends more events at the same position.
local dock_reveal_seconds = 0.4
local edge_since, edge_x
local last_x, last_y
local function warp_sidecar(event, ws)
  local x, y = event.x, event.y
  local px, py = last_x, last_y
  last_x, last_y = x, y
  if not py or (y == py and not edge_since and event.type ~= "mouse_dragged") then
    return
  end
  local displays = ws:displays()
  if #displays ~= 3 then
    return
  end
  local studio, lg, sidecar
  for _, d in ipairs(displays) do
    local key = display_key(d)
    if key == "a" then
      studio = d
    elseif key == "b" then
      lg = d
    elseif key == "c" then
      sidecar = d
    end
  end
  if not studio or not lg or not sidecar or sidecar.y < lg.y + lg.height then
    return
  end
  -- Paneru omits each menu bar. LG's bottom is Sidecar's physical top.
  local bottom = studio.y + studio.height
  local top = lg.y + lg.height
  -- Map a Sidecar-wide span at Studio's bottom center onto Sidecar 1:1.
  -- Land 8 points inside Sidecar or 100 above Studio's edge to clear the Dock.
  local left = (studio.width - sidecar.width) / 2
  local tx, ty
  local at_edge = y >= bottom - 1 and y < bottom and x >= left and x < left + sidecar.width
  if not at_edge then
    edge_since = nil
  elseif event.type ~= "mouse_dragged" and (edge_since or dock_autohides()) then
    local now = ffi.C.CFAbsoluteTimeGetCurrent()
    -- Sliding along the Dock to pick an icon should never count as a push.
    if not edge_since or math.abs(x - edge_x) > 12 then
      edge_since, edge_x = now, x
    end
    if now - edge_since < dock_reveal_seconds or x ~= px then
      return
    end
  end
  if at_edge then
    edge_since = nil
    tx, ty = sidecar.x + x - left, sidecar.y + 8
  -- Ignore jumps that land 400+ points into LG, such as cycling displays.
  elseif py >= top and py < sidecar.y + sidecar.height and y < top
      and px >= sidecar.x and px < sidecar.x + sidecar.width
      and top - y < 400 then
    tx, ty = left + px - sidecar.x, bottom - 100
  end
  if tx then
    ffi.C.CGWarpMouseCursorPosition(ffi.new("PaneruPoint", tx, ty))
    -- Start the next crossing check at the landing point to avoid bouncing.
    last_x, last_y = tx, ty
  end
end

-- Paneru sends drag events instead of mouse moves while a button is held.
paneru.on("mouse_moved", warp_sidecar)
paneru.on("mouse_dragged", warp_sidecar)

-- Cycle top to bottom: Studio, LG, Sidecar. IDs can change on reconnect.
local function cycle_display(move)
  return function(ws)
    local displays = ws:displays()
    if #displays < 2 then
      return
    end
    table.sort(displays, function(a, b)
      return a.y < b.y or (a.y == b.y and a.x < b.x)
    end)
    local current, pointer
    local point = not move and pointer_position()
    for index, display in ipairs(displays) do
      if display.active then
        current = index
      end
      if point and point.x >= display.x and point.x < display.x + display.width
          and point.y >= display.y and point.y < display.y + display.height then
        pointer = index
      end
    end

    -- Tab starts at the pointer. Shift+Tab follows the focused window's display.
    local origin = pointer or current
    if not origin then
      return
    end
    -- Paneru's nextdisplay picks the first other display, not a full cycle.
    local target = displays[origin % #displays + 1]
    paneru.run((move and "window displaymove " or "mouse display ") .. target.id)
  end
end

paneru.bind("alt + ctrl - tab", cycle_display(false))
paneru.bind("alt + ctrl + shift - tab", cycle_display(true))

-- ws:displays() excludes the menu bar but includes the Dock. With a side
-- Dock its reserved width is unknown to Lua, so let Paneru size every column.
local orientation_key = preference_string("orientation")
local bottom_dock = preference_string("bottom")
local function automatic_width(display, ratio)
  local orientation = ffi.C.CFPreferencesCopyAppValue(orientation_key, dock_app)
  if orientation == nil then
    return
  end
  local bottom = ffi.C.CFEqual(orientation, bottom_dock) ~= 0
  ffi.C.CFRelease(orientation)
  if bottom then
    local padding = paneru.config.padding
    return math.floor((display.width - padding.left - padding.right) * ratio + 0.5)
  end
end

local function equalize(ws, columns, display)
  if #columns == 0 then
    return
  end
  -- One column fills the screen, two split it, and three or more scroll
  -- at one-third width with the default max_visible_columns of 3.
  local ratio = 1 / math.min(#columns, max_visible_columns)
  -- Only additions use the width shortcut. After a close, a snapshot can
  -- still show a target width that won't survive the native reshuffle.
  local width = display and automatic_width(display, ratio)
  -- Target the focused stack member for native viewport adjustment. Let
  -- Paneru choose focus on open/close; this snapshot may still name the opener.
  local focused = ws:focused()
  local changed = false
  for _, column in ipairs(columns) do
    local target = column[1]
    local resize = not width
    for _, id in ipairs(column) do
      if id == focused then
        target = id
      end
      if not resize then
        local window = ws:window(id)
        local frame = window and window.frame
        resize = type(frame) ~= "table" or frame.width ~= width
      end
    end
    if resize then
      ws = ws:width(target, ratio)
      changed = true
    end
  end
  if changed then
    return ws
  end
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

  -- Each display has its own workspace 1, 2 and 3.
  local key, active
  for _, display in ipairs(ws:displays()) do
    if display.active then
      active = display
      key = display.id .. ":" .. workspace
      break
    end
  end
  if not key then
    return
  end

  local columns = ws:columns()
  -- Sort both levels so swapping columns or reordering a stack keeps manual
  -- widths. Adding, removing or regrouping windows triggers equalization.
  local groups, count = {}, 0
  for i, column in ipairs(columns) do
    count = count + #column
    table.sort(column)
    groups[i] = table.concat(column, ",")
  end
  table.sort(groups)
  local layout = table.concat(groups, "|")
  local previous = layouts[key]
  if previous and previous.layout == layout then
    return
  end
  -- Focus or move can report the new layout before window_destroyed.
  -- Compare membership counts instead of relying on event order.
  local added = previous and count > previous.count
  local result = equalize(ws, columns, added and active)
  layouts[key] = { layout = layout, count = count }
  return result
end

paneru.on("window_spawned", equalize_on_change)
paneru.on("window_destroyed", equalize_on_change)
paneru.on("window_moved", equalize_on_change)
paneru.on("window_focused", equalize_on_change)
paneru.on("space_changed", equalize_on_change)

