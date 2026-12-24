-- Reads a Hyprland Lua configuration without running anything of it for
-- real: its window rules (P5-016, the "Import" of Settings → Windows) or its
-- settings (P5-031, Settings → Import from Hyprland).
--
--   lua luaConfigReader.lua <hyprland.lua> [rules|settings]
--
-- The configuration runs in a sandbox: `hl` is a stand-in whose
-- `window_rule` (or, for the settings, the functions in SETTINGS) records its
-- arguments and whose every other function does nothing; `require("a.b")` loads <dir>/a/b.lua into the same sandbox (only
-- under the configuration's directory); `os.getenv` gives "" and `io.open`
-- nil, so no file but the configuration's own Lua is read and no command
-- runs. There is no `debug`, `load` with binary chunks, `package` or real
-- `os`/`io`. A run that takes too many steps is stopped.
--
-- Prints one line per rule: a JSON object with the rule's table (strings,
-- numbers, booleans and nested tables); for the settings, one per call, in
-- order: { call, args, files } with files true when the module had asked for
-- a file by then (which it did not get, so what it takes from it is not
-- real). Then "error <module>: <message>"
-- lines for the modules that failed.

local path = arg[1]
if type(path) ~= "string" or path == "" then
    io.stderr:write("usage: luaConfigReader.lua <hyprland.lua> [rules|settings]\n")
    os.exit(2)
end
local dir = path:match("^(.*)/[^/]*$") or "."

local function json(v)
    local t = type(v)
    if t == "string" then
        return '"' .. v:gsub('[%c"\\]', function(c)
            if c == '"' then return '\\"' elseif c == "\\" then return "\\\\" end
            return string.format("\\u%04x", c:byte())
        end) .. '"'
    elseif t == "number" then
        if v ~= v or v == math.huge or v == -math.huge then return "null" end
        return tostring(v)
    elseif t == "boolean" then
        return tostring(v)
    elseif t == "table" then
        local parts = {}
        if #v > 0 then
            for _, item in ipairs(v) do parts[#parts + 1] = json(item) end
            return "[" .. table.concat(parts, ",") .. "]"
        end
        for k, item in pairs(v) do
            if type(k) == "string" then parts[#parts + 1] = json(k) .. ":" .. json(item) end
        end
        return "{" .. table.concat(parts, ",") .. "}"
    end
    return "null"
end

local SETTINGS = { config = true, monitor = true, animation = true, curve = true, gesture = true, device = true }
local wantSettings = arg[2] == "settings"
local records = {}
local errors = {}
-- The module running now has asked for a file.
local files = false

-- Anything reached from `hl` (hl.dsp.window.move(...)) is a stand-in that
-- can be indexed and called and does nothing, but what is recorded.
local stub
stub = setmetatable({}, { __index = function() return stub end, __call = function() return stub end })
local hl = setmetatable({}, {
    __index = function(self, key)
        if wantSettings and SETTINGS[key] then
            return function(...)
                records[#records + 1] = { call = key, args = { ... }, files = files }
            end
        elseif key == "window_rule" and not wantSettings then
            return function(rule)
                if type(rule) == "table" then records[#records + 1] = rule end
            end
        end
        return stub
    end
})

local env
local loading = {}
local function sandboxRequire(name)
    if type(name) ~= "string" or not name:match("^[%w_][%w_.%-]*$") or name:find("%.%.") then
        error("module name not allowed: " .. tostring(name))
    end
    if loading[name] then return end
    loading[name] = true
    local file = dir .. "/" .. name:gsub("%.", "/") .. ".lua"
    local chunk, err = loadfile(file, "t", env)
    if not chunk then
        errors[#errors + 1] = name .. ": " .. tostring(err)
        return
    end
    local outer = files
    files = false
    local ok, runErr = pcall(chunk)
    files = outer
    if not ok then errors[#errors + 1] = name .. ": " .. tostring(runErr) end
end

env = {
    hl = hl,
    require = sandboxRequire,
    os = { getenv = function() return "" end, time = os.time, date = function() return "" end },
    io = { open = function() files = true return nil end },
    string = string, table = table, math = math, utf8 = utf8,
    pairs = pairs, ipairs = ipairs, next = next, select = select, type = type,
    tostring = tostring, tonumber = tonumber, pcall = pcall, error = error,
    assert = assert, setmetatable = setmetatable, getmetatable = getmetatable,
    rawget = rawget, rawset = rawset, rawequal = rawequal, rawlen = rawlen,
    print = function() end
}
env._G = env

-- Stops a configuration that loops.
debug.sethook(function() error("too many steps") end, "", 50000000)

local chunk, err = loadfile(path, "t", env)
if not chunk then
    errors[#errors + 1] = "hyprland: " .. tostring(err)
else
    local ok, runErr = pcall(chunk)
    if not ok then errors[#errors + 1] = "hyprland: " .. tostring(runErr) end
end
debug.sethook()

for _, record in ipairs(records) do
    print(json(record))
end
for _, e in ipairs(errors) do
    print("error " .. e:gsub("\n", " "))
end
