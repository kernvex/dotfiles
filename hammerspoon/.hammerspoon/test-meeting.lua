#!/usr/bin/env lua
--[[ Meeting mode's decisions, asserted without Hammerspoon.

`meeting.plan` is meeting mode's pure seam, as `slots.resolve` is the slots'
(see docs/adr/0018-meeting-mode-writes-the-meeting-folder.md). It decides which
spaces the picker offers, what a meeting is called and where its folder goes,
the text of `session.json`, and which windows belong on which display. It
touches no window, no display and no file, so this runs anywhere.

The last cases hand the `session.json` this module writes to the meeting folder
contract's own validator, `meeting_folder.py`, when it is on this machine. Two
variables point at it; without them those cases are skipped, and say so:

  TRANSCRIPT_DIR     the directory holding meeting_folder.py
  TRANSCRIPT_PYTHON  an interpreter that can import it (default: python3)

Run:  lua test-meeting.lua          (exit 0 = every case passed)
      Hammerspoon ships Lua 5.4, so run this on 5.4 — `brew install lua@5.4`,
      binary at /opt/homebrew/opt/lua@5.4/bin/lua.

Every name below is invented.
]]

package.path = (arg[0]:match("(.*/)") or "./") .. "?.lua;" .. package.path
local plan = require("meeting.plan")

local check = require("testing").check

-- ---------------------------------------------------------------------------
-- the folder name: one rule shared byte for byte with the contract's Python
-- and the review app's Go. These cases are the contract's own.

for _, case in ipairs({
  { "Standup", "standup" },
  { "Sprint Review: Q4 / ABC-12", "sprint-review-q4-abc-12" },
  { "  1:1 -- weekly  ", "1-1-weekly" },
  { "Café sync", "caf-sync" },
  { string.rep("x", 70), string.rep("x", 60) },
  { string.rep("a", 59) .. " b", string.rep("a", 59) },
}) do
  check("folder name of " .. string.format("%q", case[1]), plan.folder_name(case[1]), case[2])
end

-- ---------------------------------------------------------------------------
-- the space picker: every space the space list command prints, then Interviews

local INTERVIEWS = { space = "interviews", label = "Interviews", asks_company = true }

check("each listed space is offered as it is, in the list's order, then Interviews",
  plan.spaces("northwind\nacme-2\n"),
  { offered = { { space = "northwind", label = "northwind" },
                { space = "acme-2", label = "acme-2" },
                INTERVIEWS },
    refused = {} })

check("blank lines, the spaces around a name and a missing last newline are ignored",
  plan.spaces("\n  northwind \r\n\nacme-2"),
  { offered = { { space = "northwind", label = "northwind" },
                { space = "acme-2", label = "acme-2" },
                INTERVIEWS },
    refused = {} })

-- A space is a folder name and the contract allows only lower case, digits and
-- single hyphens. A name otherwise is refused, with the reason, and never
-- rewritten: a rewritten name would file the meeting under a space no other
-- part knows.
for _, name in ipairs({ "Northwind", "acme group", "-acme", "acme-", "acme--2", "acme_2",
                        '{"spaces": ["acme"]}' }) do
  local result = plan.spaces(name .. "\nfernwood\n")
  check(string.format("a space listed as %q is refused, and the rest still offered", name),
    { offered = result.offered, refused = #result.refused, name = result.refused[1].name },
    { offered = { { space = "fernwood", label = "fernwood" }, INTERVIEWS },
      refused = 1, name = name })
  check(string.format("refusing %q says why", name),
    (result.refused[1].reason or ""):find("lower case", 1, true) ~= nil, true)
end

check("a listed space called interviews would share the interviews space, so it is refused",
  (plan.spaces("interviews\n").refused[1] or {}).reason ~= nil,
  true)

check("an empty list still offers Interviews",
  plan.spaces(""),
  { offered = { INTERVIEWS }, refused = {} })

check("when the list cannot be read, Interviews is still offered and the reason kept",
  plan.spaces(nil, "exit 127: command not found"),
  { offered = { INTERVIEWS }, refused = {},
    warning = "the space list could not be read: exit 127: command not found" })

-- ---------------------------------------------------------------------------
-- the meeting name: suggested from the Teams meeting window

local TEAMS = "Microsoft Teams"

-- plan.meeting_window gives the window itself; these cases name it by id.
local function meeting_id(windows)
  local window = plan.meeting_window(windows)
  return window and window.id
end

check("the meeting window is the Teams window that is not one of its main views",
  meeting_id({
    { id = 1, app = TEAMS, mru_rank = 1, title = "Chat | Northwind | Microsoft Teams" },
    { id = 2, app = TEAMS, mru_rank = 2, title = "Sprint Review | Microsoft Teams" },
    { id = 3, app = "WezTerm", mru_rank = 3, title = "Sprint Review" },
  }),
  2)

check("with no meeting window there is nothing to suggest from",
  meeting_id({
    { id = 1, app = TEAMS, mru_rank = 1, title = "Calendar | Microsoft Teams" },
    { id = 4, app = "Slack", mru_rank = 2, title = "Standup | Slack" },
  }),
  nil)

-- Two meetings open is a mistake in progress, but the one in front is the one
-- the operator is looking at. List position must not decide it.
check("of two meeting windows, the most recently used is the meeting",
  meeting_id({
    { id = 7, app = TEAMS, mru_rank = 4, title = "Old call | Microsoft Teams" },
    { id = 8, app = TEAMS, mru_rank = 2, title = "Sprint Review | Microsoft Teams" },
  }),
  8)

check("a window of Teams' classic app counts too",
  meeting_id({
    { id = 5, app = "Microsoft Teams classic", mru_rank = 1, title = "Standup | Microsoft Teams" },
  }),
  5)

check("an untitled Teams window is not taken for the meeting",
  meeting_id({ { id = 6, app = TEAMS, mru_rank = 1, title = "" } }),
  nil)

check("the suggested name is the window title without Teams' own suffixes",
  plan.suggest_name("Sprint Review: Q4 | Microsoft Teams"),
  "Sprint Review: Q4")

check("a title with no suffix is suggested whole, trimmed",
  plan.suggest_name("  Standup  "),
  "Standup")

check("no title, no suggestion",
  plan.suggest_name(nil),
  "")

check("a name with a letter or digit in it is accepted",
  plan.name_problem("1:1"),
  nil)

for _, name in ipairs({ "", "   ", "???", "éé" }) do
  check(string.format("a name like %q is refused, so the prompt asks again", name),
    type(plan.name_problem(name)), "string")
end

-- The prompt, scripted: each call takes the next answer and records what the
-- dialog showed.
local function scripted(answers)
  local shown = {}
  local function prompt(message, detail, suggestion)
    shown[#shown + 1] = { message = message, detail = detail, suggestion = suggestion }
    local answer = table.remove(answers, 1)
    return answer[1], answer[2]
  end
  return prompt, shown
end

do
  local prompt, shown = scripted({ { "OK", "???" }, { "OK", "  " }, { "OK", "Standup" } })
  check("the prompt asks until the name can name a folder",
    plan.ask(prompt, "What is the meeting called?", "Sprint"), "Standup")
  check("each time it says why the last answer was refused, and offers it to edit",
    shown,
    { { message = "What is the meeting called?", detail = "", suggestion = "Sprint" },
      { message = "What is the meeting called?", detail = plan.name_problem("???"),
        suggestion = "???" },
      { message = "What is the meeting called?", detail = plan.name_problem("  "),
        suggestion = "  " } })
end

do
  local prompt, shown = scripted({ { "OK", "???" }, { "Cancel", "Standup" } })
  check("cancelling at any time gives no name", plan.ask(prompt, "Which company?"), nil)
  check("with no suggestion the first prompt is empty", shown[1].suggestion, "")
end

-- ---------------------------------------------------------------------------
-- the meeting folder and its session.json

-- What os.date("*t") and os.date("%z") give for 09:30:00 on 7 December 2026 in
-- a zone five hours behind UTC.
local CLOCK = { year = 2026, month = 12, day = 7, hour = 9, min = 30, sec = 0 }

local space_meeting = plan.start({
  space = "example-space", meeting_name = "Sprint Review: Q4", clock = CLOCK, offset = "-0500" })

check("a meeting is filed under its space by date, time and name",
  space_meeting.folder, "example-space/2026-12-07_0930_sprint-review-q4")

check("a meeting's session.json names the space, the meeting and its start, and no recorder yet",
  plan.encode(space_meeting.session),
  '{\n'
  .. '  "schema": 1,\n'
  .. '  "space": "example-space",\n'
  .. '  "meeting_name": "Sprint Review: Q4",\n'
  .. '  "started_at": "2026-12-07T09:30:00-05:00",\n'
  .. '  "recorders": {}\n'
  .. '}\n')

local interview = plan.start({
  space = "interviews", company = "Example Company Ltd.", meeting_name = "Intro call",
  clock = { year = 2026, month = 11, day = 25, hour = 23, min = 5, sec = 9 }, offset = "+0330" })

check("an interview is filed under interviews and the company's folder name",
  interview.folder, "interviews/example-company-ltd/2026-11-25_2305_intro-call")

-- The name says what the operator's clock said; the offset travels in the
-- session, with its minutes, never converted to another zone.
check("an interview's session.json carries the company as typed and a half-hour offset",
  plan.encode(interview.session),
  '{\n'
  .. '  "schema": 1,\n'
  .. '  "space": "interviews",\n'
  .. '  "company": "Example Company Ltd.",\n'
  .. '  "meeting_name": "Intro call",\n'
  .. '  "started_at": "2026-11-25T23:05:09+03:30",\n'
  .. '  "recorders": {}\n'
  .. '}\n')

check("names are kept as typed but without the spaces around them",
  plan.start({ space = "example-space", meeting_name = "  Standup ", clock = CLOCK,
               offset = "-0500" }).session.meeting_name,
  "Standup")

local stopped = plan.stop(space_meeting.session,
  { year = 2026, month = 12, day = 7, hour = 10, min = 2, sec = 41 }, "-0500")

check("stopping adds when meeting mode stopped and keeps the rest",
  plan.encode(stopped),
  '{\n'
  .. '  "schema": 1,\n'
  .. '  "space": "example-space",\n'
  .. '  "meeting_name": "Sprint Review: Q4",\n'
  .. '  "started_at": "2026-12-07T09:30:00-05:00",\n'
  .. '  "stopped_at": "2026-12-07T10:02:41-05:00",\n'
  .. '  "recorders": {}\n'
  .. '}\n')

check("stopping leaves the started session as it was",
  space_meeting.session.stopped_at, nil)

-- The recorders are started by a later change; their entries pass through as
-- the contract spells them, in one order so the file never churns.
check("recorders are written by name, each with its state and what it reported",
  plan.encode(plan.with_recorders(space_meeting.session, {
    obs = { state = "stopped", file = "video.mp4" },
    loom = { state = "failed", error = "not signed in" },
    macwhisper = { state = "recording" },
  })):match('"recorders": (.-)\n}\n$'),
  '{\n'
  .. '    "loom": {"state": "failed", "error": "not signed in"},\n'
  .. '    "macwhisper": {"state": "recording"},\n'
  .. '    "obs": {"state": "stopped", "file": "video.mp4"}\n'
  .. '  }')

check("a typed quote, backslash or control character cannot break the JSON",
  plan.encode(plan.start({ space = "example-space", meeting_name = 'The "big" one\\\tq',
    clock = CLOCK, offset = "-0500" }).session):match('"meeting_name": (.-),\n'),
  '"The \\"big\\" one\\\\\\tq"')

check("non-ASCII letters are written as they were typed",
  plan.encode(plan.start({ space = "example-space", meeting_name = "Café sync",
    clock = CLOCK, offset = "-0500" }).session):match('"meeting_name": (.-),\n'),
  '"Café sync"')

-- ---------------------------------------------------------------------------
-- the recorders' entries: what each start and stop gives, as session.json says it

check("a recorder's entry is kept as it answered it",
  plan.recorder_entry(true, { state = "recording", file = "mic.m4a" }),
  { state = "recording", file = "mic.m4a" })

check("a recorder that raised is failed, with what it raised",
  plan.recorder_entry(false, "connection refused"),
  { state = "failed", error = "connection refused" })

check("a recorder that answered no entry is failed, saying what it answered",
  plan.recorder_entry(true, nil),
  { state = "failed", error = "answered nil, not an entry" })

check("a state the contract does not know is a failure",
  plan.recorder_entry(true, { state = "paused" }),
  { state = "failed", error = "answered the state paused" })

check("a failure that says nothing is given a reason, as the contract needs one",
  plan.recorder_entry(true, { state = "failed", error = "  " }),
  { state = "failed", error = "failed without saying why" })

check("a failure is said aloud, naming the recorder and what it was doing",
  plan.recorder_alert("loom", "start", { state = "failed", error = "not signed in" }),
  "loom failed to start: not signed in")

check("nothing is said of a recorder that did not fail",
  plan.recorder_alert("loom", "stop", { state = "stopped" }),
  nil)

-- ---------------------------------------------------------------------------
-- the displays: the meeting alone on the recorded display, filling it

check("the meeting window goes to the recorded display, everything there leaves it",
  plan.arrange({ recorded = "R", extended = "E", meeting = 2, windows = {
    { id = 1, screen = "R", fills = false },
    { id = 2, screen = "E", fills = false },
    { id = 3, screen = "E", fills = false },
    { id = 4, screen = "R", fills = true },
  } }),
  { moves = { { id = 1, to = "extended" }, { id = 2, to = "recorded" },
              { id = 4, to = "extended" } } })

check("a meeting window already filling the recorded display is left alone",
  plan.arrange({ recorded = "R", extended = "E", meeting = 2, windows = {
    { id = 2, screen = "R", fills = true } } }),
  { moves = {} })

check("a meeting window on the recorded display but not filling it is made to fill it",
  plan.arrange({ recorded = "R", extended = "E", meeting = 2, windows = {
    { id = 2, screen = "R", fills = false } } }),
  { moves = { { id = 2, to = "recorded" } } })

-- No Teams meeting yet: the recorded display is still cleared, so nothing
-- private is on it when the meeting window does appear.
check("with no meeting window the recorded display is cleared all the same",
  plan.arrange({ recorded = "R", extended = "E", meeting = nil, windows = {
    { id = 1, screen = "R", fills = false } } }),
  { moves = { { id = 1, to = "extended" } } })

check("without the recorded display nothing moves, and the reason is given",
  plan.arrange({ recorded = nil, extended = "E", meeting = 2, windows = {
    { id = 2, screen = "E", fills = false } } }),
  { moves = {}, problem = "the recorded display is not connected" })

check("a window on the recorded display with no extended display to go to is a problem",
  plan.arrange({ recorded = "R", extended = nil, meeting = 2, windows = {
    { id = 1, screen = "R", fills = false } } }),
  { moves = {}, problem = "there is no extended display to move other windows to" })

-- ---------------------------------------------------------------------------
-- the contract's own validator agrees: each session.json above, written into a
-- folder where its session says it belongs, has no problem `folder_problems`
-- can find. It also checks the folder sits where the session says, so this
-- holds the folder name and the session to each other, not just to themselves.

local function shell_quote(text) return "'" .. text:gsub("'", "'\\''") .. "'" end

local function run(command)
  local pipe = io.popen(command .. " 2>&1")
  local output = pipe:read("a")
  local ok = pipe:close()
  return ok, output
end

local transcript_dir = os.getenv("TRANSCRIPT_DIR")
local python = os.getenv("TRANSCRIPT_PYTHON") or "python3"
local validator = transcript_dir and io.open(transcript_dir .. "/meeting_folder.py")

if not validator then
  require("testing").skip("the contract's validator (set TRANSCRIPT_DIR to the directory"
    .. " holding meeting_folder.py, and TRANSCRIPT_PYTHON to its interpreter)")
else
  validator:close()
  local _, root = run("mktemp -d")
  root = root:gsub("%s+$", "")
  local VALIDATE = "import sys, json; sys.path.insert(0, sys.argv[1]);"
    .. " import meeting_folder as mf; print(json.dumps(mf.folder_problems(sys.argv[2])))"

  local function problems_in(meeting, session)
    local folder = root .. "/" .. meeting.folder
    assert(run("mkdir -p " .. shell_quote(folder)))
    local file = assert(io.open(folder .. "/session.json", "w"))
    file:write(plan.encode(session or meeting.session))
    file:close()
    local ok, output = run(table.concat({ shell_quote(python), "-I -c",
      shell_quote(VALIDATE), shell_quote(transcript_dir), shell_quote(folder) }, " "))
    return ok and output:gsub("%s+$", "") or ("validator failed: " .. output)
  end

  check("validator: a meeting as started", problems_in(space_meeting), "[]")
  check("validator: a meeting as stopped", problems_in(space_meeting, stopped), "[]")
  check("validator: an interview", problems_in(interview), "[]")
  check("validator: recorders as the contract spells them",
    problems_in(space_meeting, plan.with_recorders(stopped, {
      macwhisper = { state = "recording" },
      loom = { state = "failed", error = "not signed in" } })),
    "[]")
  check("validator: a name in quotes, with a tab",
    problems_in(plan.start({ space = "example-space", meeting_name = 'The "big"\tone',
      clock = CLOCK, offset = "-0500" })),
    "[]")
  -- And it does disagree when it should: a session filed in the wrong place.
  local misfiled = plan.start({ space = "example-space", meeting_name = "Standup",
    clock = CLOCK, offset = "-0500" })
  check("validator: a folder the session does not name is caught",
    problems_in({ folder = "example-space/2026-12-07_0931_standup" }, misfiled.session) ~= "[]",
    true)

  run("rm -rf " .. shell_quote(root))
end

-- ---------------------------------------------------------------------------

require("testing").finish()
