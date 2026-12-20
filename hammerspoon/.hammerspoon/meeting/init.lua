--[[ Meeting mode: one key into a recorded meeting, and the same key out.

Entering asks which space the meeting belongs to (each one the space list
command prints, then Interviews, which also asks for the company) and the
meeting's name, suggested from the Teams meeting window's title. Then it makes
the meeting folder and its `session.json`, starts the recorders (`meeting.recorders`,
none yet), puts the Teams meeting window alone on the recorded display, filling
it, moves every other window to the extended display and keeps sending back
any that arrive there, and turns on the Recording Focus. Leaving turns the
Focus off, stops the recorders, puts the windows back and closes `session.json`.

See docs/adr/0018-meeting-mode-writes-the-meeting-folder.md and CONTEXT.md's
meeting terms. Every decision is in `meeting.plan` (test-meeting.lua); this
module is wiring, and the window, Focus and display behaviour is checked by
hand: docs/notes/meeting-mode-checklist.md.
]]

local plan = require("meeting.plan")
local files = require("meeting.files")
local desktop = require("meeting.desktop")
local recorders = require("meeting.recorders")

local M = {}

local active = nil      -- the meeting while meeting mode is on (as files.save_active)
local unguard = nil     -- stops the guard
local busy = false      -- the prompt is open: a second press must not start another
local config = nil

-- Alerts go to the extended display: the recorded display is in the video.
local function say(text, seconds)
  local extended
  if config then extended = select(2, desktop.screens(config)) end
  hs.alert.show("meeting mode: " .. text, {}, extended or hs.screen.primaryScreen(),
    seconds or 4)
end

local function clock_now()
  local now = os.time()
  return os.date("*t", now), os.date("%z", now)
end

-- Runs a Focus shortcut by its name in the private config. The Focus itself,
-- and the two shortcuts that set it, are made by hand: macOS gives no other way
-- in. A missing shortcut is said aloud, never silent, because the Focus is what
-- keeps other notifications out of the recording.
local function focus(which)
  local name = config.focus and config.focus[which]
  if name == nil then
    say("no focus." .. which .. " shortcut in the config: the Recording Focus is NOT "
      .. (which == "on" and "on, so notifications are not silenced" or "turned off"), 8)
    return
  end
  local task = hs.task.new("/usr/bin/shortcuts", function(code, _, err)
    if code ~= 0 then
      say(string.format("the Focus shortcut %q failed: %s", name, err or code), 8)
    end
  end, { "run", name })
  if task == nil or not task:start() then
    say(string.format("could not run the Focus shortcut %q", name), 8)
  end
end

-- Each recorder's entry for session.json (plan.recorder_entry). A failure is
-- said at once.
local function each_recorder(verb)
  local entries = {}
  for _, recorder in ipairs(recorders) do
    local entry = plan.recorder_entry(pcall(recorder[verb],
      { folder = active.folder, session = active.session, config = config }))
    local alert = plan.recorder_alert(recorder.name, verb, entry)
    if alert then say(alert, 10) end
    entries[recorder.name] = entry
  end
  return entries
end

local function save()
  local ok, err = files.save_active(active)
  if not ok then say("could not save its state: " .. tostring(err), 8) end
end

-- Sends one window to where it belongs: the guard's work, once per window
-- event. A Teams meeting window that opens after meeting mode started becomes
-- the meeting window, if there was none.
local function guard(window)
  if active == nil then return end
  local recorded, extended = desktop.screens(config)
  if active.meeting == nil and desktop.meeting_window({ desktop.describe(window) }) then
    active.meeting = window:id()
    save()
  end
  local _, problem = desktop.arrange(recorded, extended, active.meeting,
    { [window:id()] = window })
  if problem then say(problem, 6) end
end

local function arm()
  if unguard then unguard() end
  unguard = desktop.guard(guard)
end

local function begin(choice, company, name)
  local clock, offset = clock_now()
  local meeting = plan.start({ space = choice.space, company = company, meeting_name = name,
                               clock = clock, offset = offset })
  local folder, err = files.create_folder(config.recordings_root, meeting.folder,
    plan.encode(meeting.session))
  if folder == nil then
    say(err, 8)
    return
  end
  local windows, handles = desktop.windows()
  active = { folder = folder, session = meeting.session,
             meeting = desktop.meeting_window(windows), frames = {} }
  save()

  local entries = each_recorder("start")
  if next(entries) then
    active.session = plan.with_recorders(active.session, entries)
    files.write_session(folder, plan.encode(active.session))
    save()
  end

  local recorded, extended = desktop.screens(config)
  local _, problem = desktop.arrange(recorded, extended, active.meeting, handles,
    function(id, frame)
      active.frames[#active.frames + 1] = { id = id, x = frame.x, y = frame.y,
                                            w = frame.w, h = frame.h }
    end)
  save()
  arm()
  focus("on")
  if problem then
    say(problem .. ": the recorded display is NOT cleared", 10)
  elseif active.meeting == nil then
    say("on, but no Teams meeting window yet: it goes to the recorded display when it opens", 6)
  else
    say("on, recording into " .. meeting.folder)
  end
end

-- One name prompt, as plan.ask asks it.
local function prompt(message, detail, suggestion)
  hs.focus()
  return hs.dialog.textPrompt(message, detail, suggestion, "OK", "Cancel")
end

local function ask(message, suggestion)
  return plan.ask(prompt, message, suggestion)
end

local function chosen(choice)
  busy = false
  if choice == nil then return end
  local company
  if choice.asks_company then
    company = ask("Which company is the interview with?")
    if company == nil then return end
  end
  local windows = desktop.windows()
  local _, title = desktop.meeting_window(windows)
  local name = ask("What is the meeting called?", plan.suggest_name(title))
  if name == nil then return end
  begin(choice, company, name)
end

local function pick(spaces)
  for _, space in ipairs(spaces.refused) do
    say(string.format("not offering %q: %s", space.name, space.reason), 8)
  end
  if spaces.warning then say(spaces.warning, 8) end
  local rows = {}
  for _, space in ipairs(spaces.offered) do
    rows[#rows + 1] = { text = space.label, space = space.space,
                        asks_company = space.asks_company }
  end
  local chooser = hs.chooser.new(chosen)
  chooser:placeholderText("Which space is this meeting in?")
  chooser:choices(rows)
  chooser:show()
end

local function start()
  local err
  config, err = files.config()
  if config == nil then
    say(err, 8)
    return
  end
  local problem = files.root_problem(config.recordings_root)
  if problem then
    say(problem, 8)
    return
  end
  busy = true
  local command = config.spaces_command
  local ok, task = pcall(hs.task.new, command[1], function(code, out, stderr)
    if code ~= 0 then
      pick(plan.spaces(nil, string.format("exit %d: %s", code, stderr or "")))
      return
    end
    pick(plan.spaces(out))
  end, table.move(command, 2, #command, 1, {}))
  if not ok or task == nil or not task:start() then
    pick(plan.spaces(nil, "could not run " .. command[1]))
  end
end

local function stop()
  if unguard then unguard() unguard = nil end
  focus("off")
  local entries = each_recorder("stop")
  local session = files.read_session(active.folder) or active.session
  if next(entries) then session = plan.with_recorders(session, entries) end
  local clock, offset = clock_now()
  local ok, err = files.write_session(active.folder, plan.encode(plan.stop(session, clock, offset)))
  if not ok then say("could not close session.json: " .. tostring(err), 10) end
  desktop.restore(active.frames)
  files.clear_active()
  active = nil
  say("off")
end

-- The key. Enters meeting mode, or leaves it if it is on.
function M.toggle()
  if busy then return end
  if active then
    config = config or files.config()
    if config == nil then
      say("cannot read the config to leave cleanly; see " .. files.CONFIG, 8)
      return
    end
    stop()
  else
    start()
  end
end

-- Diagnostics: `hs -c "print(meeting.status())"`. Reads only.
function M.status()
  if active == nil then return "meeting mode is off" end
  return string.format("meeting mode is on: %s (meeting window %s, %d windows to put back)",
    active.folder, tostring(active.meeting), #active.frames)
end

-- Binds the key the private config names (`hotkey = { mods = {...}, key = "m" }`),
-- if it names one. Hyper keys are Karabiner's and reach `hammerspoon://meeting`
-- instead, as the slots do.
function M.bind()
  local settings = files.config()
  local hotkey = settings and settings.hotkey
  if type(hotkey) == "table" and hotkey.key then
    hs.hotkey.bind(hotkey.mods or {}, hotkey.key, M.toggle)
  end
end

-- A reload mid-meeting finds the marker and carries on: the guard is re-armed
-- and the next press leaves meeting mode, rather than starting a second meeting.
function M.resume()
  active = files.load_active()
  if active == nil then return end
  active.frames = active.frames or {}
  config = files.config()
  if config then arm() end
  -- Said, because after a crash or a restart a marker left behind would hold
  -- everything that waits for meeting mode to end until someone notices.
  say("still on, recording into " .. active.folder .. ": press the key to leave", 8)
end

return M
