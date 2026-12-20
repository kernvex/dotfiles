--[[ Meeting mode's decisions, as pure functions of plain data.

The seam meeting mode is tested at, as `slots.resolve` is for the slots (see
docs/adr/0018-meeting-mode-writes-the-meeting-folder.md). Nothing here reaches
Hammerspoon, a window, a display or a file: the adapters beside it collect the
world, hand it in as tables and strings, and carry out what comes back.
test-meeting.lua covers it.
]]

local M = {}

local function trim(text)
  return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- ---------------------------------------------------------------------------
-- names

M.FOLDER_NAME_MAX = 60

-- The one rule that makes a typed name into a folder name. The meeting folder
-- contract fixes it, and its Python and the review app's Go apply it too, so it
-- must agree with them byte for byte: lower-case ASCII, every run of anything
-- else one hyphen, trimmed, at most 60 characters, trimmed again. No
-- transliteration, deliberately. Written with explicit byte ranges rather than
-- %u and %w, which follow the C locale and would let a non-ASCII byte through.
function M.folder_name(text)
  local name = text:gsub("[A-Z]", function(c) return string.char(c:byte() + 32) end)
  name = name:gsub("[^a-z0-9]+", "-"):gsub("^%-+", ""):gsub("%-+$", "")
  return (name:sub(1, M.FOLDER_NAME_MAX):gsub("%-+$", ""))
end

-- ---------------------------------------------------------------------------
-- spaces

M.INTERVIEWS = "interviews"
M.INTERVIEWS_LABEL = "Interviews"

-- Whether a name is already a folder name in the contract's sense: lower case,
-- digits and single hyphens, neither leading nor trailing. Lua patterns cannot
-- say `[a-z0-9]+(-[a-z0-9]+)*`, so it is said as three checks.
local function is_folder_word(name)
  return type(name) == "string" and name:find("^[a-z0-9-]+$") ~= nil
    and name:find("^%-") == nil and name:find("%-$") == nil and name:find("%-%-") == nil
end

-- What the space picker offers. `listing` is what the space list command
-- printed: one space name per line (blank lines and the spaces around a name
-- are ignored); `failure` says why there is none. Every name that is a folder
-- name is offered as it stands, in the listing's order; every other is refused
-- with its reason and never rewritten, because a rewritten name would file the
-- meeting under a space nothing else knows. Interviews is always offered last,
-- even when the list cannot be read: an interview needs no other space.
function M.spaces(listing, failure)
  local result = { offered = {}, refused = {} }
  if type(listing) ~= "string" then
    result.warning = "the space list could not be read: " .. (failure or "no answer")
    listing = ""
  end
  for line in listing:gmatch("[^\n]+") do
    local name = trim(line)
    if name == "" then
      -- a blank line names nothing
    elseif name == M.INTERVIEWS then
      result.refused[#result.refused + 1] = { name = name,
        reason = "the space list may not name interviews: that space holds the interviews" }
    elseif is_folder_word(name) then
      result.offered[#result.offered + 1] = { space = name, label = name }
    else
      result.refused[#result.refused + 1] = { name = name,
        reason = "a space must be lower case, digits and single hyphens;"
          .. " rename it where the space list comes from to record into it" }
    end
  end
  result.offered[#result.offered + 1] =
    { space = M.INTERVIEWS, label = M.INTERVIEWS_LABEL, asks_company = true }
  return result
end

-- ---------------------------------------------------------------------------
-- the meeting window and its name

-- Teams titles every window `<what> | ... | Microsoft Teams`. Its main window's
-- `<what>` is the view it is on; a meeting window's is the meeting's subject.
-- These are the main window's views, so anything else is a meeting.
M.TEAMS_VIEWS = {
  Activity = true, Chat = true, Teams = true, Calendar = true, Calls = true,
  OneDrive = true, Files = true, Apps = true, Copilot = true, Communities = true,
  People = true, Meet = true, Planner = true, Approvals = true, Shifts = true,
  Assignments = true, Help = true, ["Microsoft Teams"] = true,
}

-- The part of a Teams title before its first ` | `: the view or the subject.
local function title_head(title)
  return trim((title or ""):match("^(.-)%s+|%s+") or title or "")
end

local function is_teams(app)
  return type(app) == "string" and app:find("^Microsoft Teams") ~= nil
end

-- Which window is the Teams meeting, from `{ id, app, title, mru_rank }`s: that
-- window's entry, or nil when there is none. Of several, the most recently used: the one the operator
-- is looking at.
function M.meeting_window(windows)
  local best
  for _, w in ipairs(windows) do
    local head = title_head(w.title)
    if is_teams(w.app) and head ~= "" and not M.TEAMS_VIEWS[head]
      and (best == nil or w.mru_rank < best.mru_rank) then
      best = w
    end
  end
  return best
end

-- The name the prompt offers, from the meeting window's title: the subject,
-- without Teams' own suffixes. Empty when there is no title.
function M.suggest_name(title)
  return title_head(title)
end

-- Why a typed meeting or company name cannot name a folder, or nil when it
-- can. A name made only of punctuation or non-ASCII letters comes out empty
-- under the folder name rule, and the contract refuses an empty one.
function M.name_problem(text)
  if trim(text or "") == "" then return "a name is needed" end
  if M.folder_name(text) == "" then
    return "a name needs a letter (a-z) or a digit to name its folder by"
  end
  return nil
end

-- Asks for a name until it can name a folder, or the operator cancels (nil).
-- `prompt(message, detail, suggestion)` shows one dialog and returns the
-- button pressed ("OK" or anything else) and the text typed; `detail` says why
-- the last answer was refused, and a refused answer is offered again to edit.
function M.ask(prompt, message, suggestion)
  local detail = ""
  suggestion = suggestion or ""
  while true do
    local button, text = prompt(message, detail, suggestion)
    if button ~= "OK" then return nil end
    local problem = M.name_problem(text)
    if problem == nil then return text end
    detail, suggestion = problem, text
  end
end

-- ---------------------------------------------------------------------------
-- the displays

-- Which windows move, from `{ recorded, extended, meeting, windows }`: the two
-- displays' ids (nil when absent), the meeting window's id (nil when there is
-- none yet), and each window as `{ id, screen, fills }`. The meeting window goes
-- to the recorded display and fills it; every other window on the recorded
-- display goes to the extended display. Run over every window when meeting
-- mode starts, and over one window each time one appears or moves, which is
-- what sends back a window dragged onto the recorded display.
--
-- Nothing moves when a move cannot be finished: half-clearing the recorded
-- display would look like it had worked.
function M.arrange(world)
  if world.recorded == nil then
    return { moves = {}, problem = "the recorded display is not connected" }
  end
  local moves = {}
  for _, w in ipairs(world.windows) do
    if w.id == world.meeting then
      if w.screen ~= world.recorded or not w.fills then
        moves[#moves + 1] = { id = w.id, to = "recorded" }
      end
    elseif w.screen == world.recorded then
      if world.extended == nil then
        return { moves = {}, problem = "there is no extended display to move other windows to" }
      end
      moves[#moves + 1] = { id = w.id, to = "extended" }
    end
  end
  return { moves = moves }
end

-- ---------------------------------------------------------------------------
-- the meeting folder and session.json

M.SCHEMA = 1

-- RFC 3339 with the UTC offset, from what os.date("*t") and os.date("%z") give
-- for one instant. The offset is written as macOS reports it, never converted:
-- the folder's name says what the operator's clock said, and this says which
-- clock that was.
local function timestamp(clock, offset)
  local sign, hours, minutes = offset:match("^([+-])(%d%d)(%d%d)$")
  assert(sign, "an offset is +HHMM or -HHMM, as os.date('%z') gives it")
  return string.format("%04d-%02d-%02dT%02d:%02d:%02d%s%s:%s", clock.year, clock.month,
    clock.day, clock.hour, clock.min, clock.sec, sign, hours, minutes)
end

-- A new meeting from the prompt's answers: `space`, `company` (interviews
-- only), `meeting_name`, and the start as `clock` and `offset`. Returns where its
-- folder goes under the recordings root, and its session, with no recorder yet
-- (they are started into the folder once it exists). Both come from the one
-- instant, so the folder's name and `started_at` cannot disagree.
function M.start(fields)
  local session = {
    schema = M.SCHEMA,
    space = trim(fields.space),
    meeting_name = trim(fields.meeting_name),
    started_at = timestamp(fields.clock, fields.offset),
    recorders = {},
  }
  local c = fields.clock
  local leaf = string.format("%04d-%02d-%02d_%02d%02d_%s", c.year, c.month, c.day, c.hour,
    c.min, M.folder_name(session.meeting_name))
  local folder = session.space .. "/" .. leaf
  if session.space == M.INTERVIEWS then
    session.company = trim(fields.company)
    folder = M.INTERVIEWS .. "/" .. M.folder_name(session.company) .. "/" .. leaf
  end
  return { folder = folder, session = session }
end

local function copy(session)
  local out = {}
  for k, v in pairs(session) do out[k] = v end
  return out
end

-- The session once meeting mode has stopped. A new table: the started one is
-- left as it was.
function M.stop(session, clock, offset)
  local out = copy(session)
  out.stopped_at = timestamp(clock, offset)
  return out
end

-- The states a recorder may be in, as the contract spells them.
M.RECORDER_STATES = { recording = true, stopped = true, failed = true }

-- A recorder's entry for session.json, from what calling its `start` or
-- `stop` gave: `ok` and `result` as pcall returns them. A recorder that
-- raised, answered anything but an entry, or answered a state the contract
-- does not know is failed, with the reason; a failure always says why,
-- because the contract refuses a failed recorder with no error.
function M.recorder_entry(ok, result)
  if not ok then
    return { state = "failed", error = tostring(result) }
  end
  if type(result) ~= "table" then
    return { state = "failed", error = "answered " .. tostring(result) .. ", not an entry" }
  end
  if not M.RECORDER_STATES[result.state] then
    return { state = "failed", error = "answered the state " .. tostring(result.state) }
  end
  if result.state == "failed" and trim(tostring(result.error or "")) == "" then
    local out = copy(result)
    out.error = "failed without saying why"
    return out
  end
  return result
end

-- What to say aloud about a recorder's entry, or nil when it did not fail.
function M.recorder_alert(name, verb, entry)
  if entry.state ~= "failed" then return nil end
  return string.format("%s failed to %s: %s", name, verb, tostring(entry.error))
end

-- The session with its recorders' entries, `{ <name> = { state, error, file } }`.
function M.with_recorders(session, recorders)
  local out = copy(session)
  out.recorders = recorders
  return out
end

local ESCAPES = { ['"'] = '\\"', ["\\"] = "\\\\", ["\b"] = "\\b", ["\f"] = "\\f",
                  ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" }

local function quote(text)
  return '"' .. tostring(text):gsub('[%c"\\]', function(c)
    return ESCAPES[c] or string.format("\\u%04x", c:byte())
  end) .. '"'
end

local function value(v)
  return type(v) == "number" and string.format("%d", v) or quote(v)
end

-- Ordered so the file reads top-down as the meeting happened, and never churns.
local SESSION_KEYS = { "schema", "space", "company", "meeting_name", "started_at",
                       "stopped_at" }
local RECORDER_KEYS = { "state", "error", "file" }

local function recorder_json(recorder)
  local parts = {}
  for _, key in ipairs(RECORDER_KEYS) do
    if recorder[key] ~= nil then parts[#parts + 1] = quote(key) .. ": " .. value(recorder[key]) end
  end
  return "{" .. table.concat(parts, ", ") .. "}"
end

-- `session.json`'s text. Written here rather than by hs.json, which cannot be
-- told that an empty `recorders` is an object, not a list, and gives keys in
-- no fixed order.
function M.encode(session)
  local lines = {}
  for _, key in ipairs(SESSION_KEYS) do
    if session[key] ~= nil then
      lines[#lines + 1] = "  " .. quote(key) .. ": " .. value(session[key])
    end
  end
  local names = {}
  for name in pairs(session.recorders or {}) do names[#names + 1] = name end
  table.sort(names)
  if #names == 0 then
    lines[#lines + 1] = '  "recorders": {}'
  else
    local entries = {}
    for _, name in ipairs(names) do
      entries[#entries + 1] = "    " .. quote(name) .. ": " .. recorder_json(session.recorders[name])
    end
    lines[#lines + 1] = '  "recorders": {\n' .. table.concat(entries, ",\n") .. "\n  }"
  end
  return "{\n" .. table.concat(lines, ",\n") .. "\n}\n"
end

return M
