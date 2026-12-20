--[[ Adapter: the displays and the windows on them.

Collects the world `plan.arrange` decides over and carries out its moves. Like
the slots' desktop adapter it sees only the active Desktop of each display:
the Accessibility interface reports nothing else (ADR 0009). A window on
another Desktop is dealt with when it next becomes visible, by the guard.
]]

local plan = require("meeting.plan")

local M = {}

-- A display is named in the private config by what macOS calls it, or by its
-- UUID; either is machine-specific, which is why neither is written here.
local function find_screen(wanted)
  if wanted == nil then return nil end
  for _, screen in ipairs(hs.screen.allScreens()) do
    if screen:name() == wanted or screen:getUUID() == wanted then return screen end
  end
  return nil
end

-- The recorded display, and the extended display other windows go to: the
-- configured one, else the display with the menu bar, else any other.
function M.screens(config)
  local recorded = find_screen(config.recorded_display)
  local extended = find_screen(config.extended_display)
  if extended == nil then
    local primary = hs.screen.primaryScreen()
    if primary ~= recorded then extended = primary end
  end
  if extended == nil or extended == recorded then
    extended = nil
    for _, screen in ipairs(hs.screen.allScreens()) do
      if screen ~= recorded then extended = screen break end
    end
  end
  return recorded, extended
end

local function fills(window, screen)
  local a, b = window:frame(), screen:frame()
  return math.abs(a.x - b.x) <= 2 and math.abs(a.y - b.y) <= 2
    and math.abs(a.w - b.w) <= 2 and math.abs(a.h - b.h) <= 2
end

local function describe(window, rank)
  local app = window:application()
  return { id = window:id(), app = app and app:name() or "", title = window:title() or "",
           mru_rank = rank }
end

-- The visible windows as the plan reads them, and their handles by id.
function M.windows()
  local list, handles = {}, {}
  for rank, window in ipairs(hs.window.orderedWindows()) do
    if window:id() then
      list[#list + 1] = describe(window, rank)
      handles[window:id()] = window
    end
  end
  return list, handles
end

-- The Teams meeting window among `windows`: its id and its title.
function M.meeting_window(windows)
  local window = plan.meeting_window(windows)
  if window == nil then return nil end
  return window.id, window.title
end

-- The world plan.arrange reasons about, for `handles` (all windows, or one).
local function world(recorded, extended, meeting, handles)
  local windows = {}
  for id, window in pairs(handles) do
    local screen = window:screen()
    windows[#windows + 1] = { id = id, screen = screen and screen:id(),
                              fills = recorded ~= nil and fills(window, recorded) }
  end
  table.sort(windows, function(a, b) return a.id < b.id end)
  return { recorded = recorded and recorded:id(), extended = extended and extended:id(),
           meeting = meeting, windows = windows }
end

-- Arranges `handles` and returns the moves made (so the caller can record
-- where they came from beforehand, via `before`), or nil and the problem.
function M.arrange(recorded, extended, meeting, handles, before)
  local decision = plan.arrange(world(recorded, extended, meeting, handles))
  if decision.problem then return nil, decision.problem end
  for _, move in ipairs(decision.moves) do
    local window = handles[move.id]
    if before then before(move.id, window:frame()) end
    if move.to == "recorded" then
      window:setFrame(recorded:frame())
    else
      window:moveToScreen(extended, false, true)
    end
  end
  return decision.moves
end

-- Puts windows back where they were, by id. A window that has closed since is
-- skipped: there is nothing to put back.
function M.restore(frames)
  for _, saved in ipairs(frames or {}) do
    local window = hs.window.get(saved.id)
    if window then window:setFrame(hs.geometry.rect(saved.x, saved.y, saved.w, saved.h)) end
  end
end

-- The guard: every window that appears, is shown or is moved while meeting
-- mode is on goes through `on_window`, which is what sends back a window
-- dragged onto the recorded display. Returns the function that stops it.
function M.guard(on_window)
  local filter = hs.window.filter.new()
  filter:subscribe({
    hs.window.filter.windowCreated, hs.window.filter.windowVisible,
    hs.window.filter.windowMoved, hs.window.filter.windowUnminimized,
  }, function(window) if window and window:id() then on_window(window) end end)
  return function() filter:unsubscribeAll() end
end

-- The plan's view of one window, for the guard.
function M.describe(window)
  return describe(window, 1)
end

return M
