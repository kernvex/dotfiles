--[[ The recorders meeting mode starts and stops: none yet.

This is the hook the recorders plug into. Each entry is

  { name = "obs" | "macwhisper" | "loom",
    start = function(meeting) return { state = ..., error = ..., file = ... } end,
    stop  = function(meeting) return { state = ..., error = ..., file = ... } end }

where `meeting` is `{ folder = <absolute path>, session = <table>, config =
<the private config> }`. Each returns its entry for `recorders` in
`session.json`, as the meeting folder contract spells it: a `state` of
`recording`, `stopped` or `failed`, an `error` in words when it failed, and
`file` when it reported one. `start` runs once the folder exists, so a recorder
can be pointed into it; `stop` runs before the windows are put back.

A recorder that raises is recorded as `failed` with the error, and the operator
is told at once, so a failure is learned before the meeting ends rather than
after.
]]

return {}
