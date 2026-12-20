--[[ The harness test-resolve.lua and test-meeting.lua share: plain Lua, no
Hammerspoon, so both run anywhere.

  local t = require("testing")
  t.check(name, actual, expected)   -- deep equality; a failure keeps both sides
  t.skip(why)                        -- a case that could not run, said on stderr
  t.finish()                         -- prints the counts; exits 1 on any failure

Nothing here is loaded by Hammerspoon itself.
]]

local M = {}

local failures = {}
local passed = 0
local skipped = 0

local function render(v, seen)
  if type(v) ~= "table" then return tostring(v) end
  seen = seen or {}
  if seen[v] then return "<cycle>" end
  seen[v] = true
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = tostring(k) end
  table.sort(keys)
  local parts = {}
  for _, k in ipairs(keys) do
    parts[#parts + 1] = k .. "=" .. render(v[k] ~= nil and v[k] or v[tonumber(k)], seen)
  end
  return "{" .. table.concat(parts, ", ") .. "}"
end

local function same(a, b)
  if type(a) ~= type(b) then return false end
  if type(a) ~= "table" then return a == b end
  for k, v in pairs(a) do if not same(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end

function M.check(name, actual, expected)
  if same(actual, expected) then
    passed = passed + 1
  else
    failures[#failures + 1] = string.format(
      "%s\n     expected: %s\n     actual:   %s", name, render(expected), render(actual))
  end
end

function M.skip(why)
  skipped = skipped + 1
  io.stderr:write("skipped: " .. why .. "\n")
end

function M.finish()
  if #failures > 0 then
    io.stderr:write(string.format("\n%d passed, %d FAILED, %d skipped\n\n",
      passed, #failures, skipped))
    for _, f in ipairs(failures) do io.stderr:write("  ✗ " .. f .. "\n\n") end
    os.exit(1)
  end
  print(string.format("%d passed, %d skipped", passed, skipped))
end

return M
