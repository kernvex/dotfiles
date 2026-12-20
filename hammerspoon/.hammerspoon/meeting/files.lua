--[[ Adapter: the files meeting mode reads and writes.

Three places, none of them in this repo:

  ~/.config/meeting-mode/config.lua     the machine's private settings: where the
                                        recordings root is mounted, the space
                                        list command, the recorded display's
                                        name, the Focus shortcuts. Never
                                        committed; `meeting-mode.example.lua`
                                        documents it with placeholders.
  ~/.local/state/meeting-mode/active.json
                                        exists exactly while meeting mode is on.
                                        It lets a reload of Hammerspoon mid-meeting
                                        pick the meeting back up, and it is the
                                        signal for anything that must wait until
                                        meeting mode is off.
  <recordings root>/<meeting folder>/session.json
                                        the meeting folder contract's session.

The session's text comes from `meeting.plan`; this only puts it on disk.
]]

local M = {}

local HOME = os.getenv("HOME")
M.CONFIG = HOME .. "/.config/meeting-mode/config.lua"
M.STATE_DIR = HOME .. "/.local/state/meeting-mode"
M.ACTIVE = M.STATE_DIR .. "/active.json"

local function is_dir(path)
  return hs.fs.attributes(path, "mode") == "directory"
end

local function exists(path)
  return hs.fs.attributes(path, "mode") ~= nil
end

-- The private config as a table, or nil and why not. Only what meeting mode
-- needs before it can ask anything is required; the rest is checked where it is
-- used, so a missing Focus shortcut does not stop a meeting folder being made.
function M.config()
  local chunk, err = loadfile(M.CONFIG)
  if chunk == nil then
    return nil, "no private config at " .. M.CONFIG .. " (" .. tostring(err)
      .. "); copy meeting-mode.example.lua there and fill it in"
  end
  local ok, config = pcall(chunk)
  if not ok or type(config) ~= "table" then
    return nil, M.CONFIG .. " does not return a table: " .. tostring(config)
  end
  for _, key in ipairs({ "recordings_root", "spaces_command", "recorded_display" }) do
    if config[key] == nil then return nil, M.CONFIG .. " has no " .. key end
  end
  if type(config.spaces_command) ~= "table" or type(config.spaces_command[1]) ~= "string" then
    return nil, "spaces_command is a list: the command's absolute path, then its arguments"
  end
  return config
end

-- The recordings root is a network share. Absent means unmounted, and a folder
-- made in its place would hold the meeting on this Mac, where nothing looks.
function M.root_problem(root)
  if not is_dir(root) then
    return "the recordings root " .. root .. " is not mounted"
  end
  return nil
end

-- mkdir -p below a root that must already exist. False and why on failure.
local function make_below(root, relative)
  local path = root
  for part in relative:gmatch("[^/]+") do
    path = path .. "/" .. part
    if not is_dir(path) then
      local ok, err = hs.fs.mkdir(path)
      if not ok then return false, "could not make " .. path .. ": " .. tostring(err) end
    end
  end
  return true
end

-- Writes beside the target and renames over it, so a reader never sees half a
-- file: processing may read a session at any moment.
local function write_whole(path, text)
  local temporary = path .. ".writing"
  local file, err = io.open(temporary, "w")
  if file == nil then return false, err end
  file:write(text)
  file:close()
  local ok, rename_err = os.rename(temporary, path)
  if not ok then return false, rename_err end
  return true
end

-- Makes the meeting folder and writes its first session.json. Refuses a folder
-- that already exists rather than share it: two meetings in one folder could
-- never be told apart again.
function M.create_folder(root, relative, text)
  local folder = root .. "/" .. relative
  if exists(folder) then
    return nil, "the meeting folder " .. relative .. " already exists"
  end
  local ok, err = make_below(root, relative)
  if not ok then return nil, err end
  ok, err = write_whole(folder .. "/session.json", text)
  if not ok then return nil, "could not write session.json: " .. tostring(err) end
  return folder
end

function M.write_session(folder, text)
  return write_whole(folder .. "/session.json", text)
end

-- A JSON object from a file, or nil when it is missing or not one.
local function read_object(path)
  local file = io.open(path)
  if file == nil then return nil end
  local text = file:read("a")
  file:close()
  local ok, object = pcall(hs.json.decode, text)
  return ok and type(object) == "table" and object or nil
end

-- The session as it is on disk now, so a stop keeps whatever the recorders
-- wrote into it during the meeting. Nil when it cannot be read.
function M.read_session(folder)
  return read_object(folder .. "/session.json")
end

-- The active-meeting marker: its folder, its session, the meeting window, and
-- where each window meeting mode moved was before, so the second press can put
-- them back even after a reload.
function M.save_active(active)
  if not is_dir(M.STATE_DIR) then make_below(HOME, M.STATE_DIR:sub(#HOME + 2)) end
  return write_whole(M.ACTIVE, hs.json.encode(active, true))
end

function M.load_active()
  local active = read_object(M.ACTIVE)
  return active and active.folder and active or nil
end

function M.clear_active()
  os.remove(M.ACTIVE)
end

return M
