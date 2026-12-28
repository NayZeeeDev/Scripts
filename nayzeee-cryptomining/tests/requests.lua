--[[ Checks requests recorded by tests/clicks.mjs against the argument rules of the real server.
     lua5.4 tests/requests.lua <resource dir> <requests.json> [more files] ]]
local ROOT = arg[1] or '.'
package.path = ROOT .. '/tests/?.lua;' .. package.path
os.getenv = function() return nil end
require('stubs')
local M = {}
assert(loadfile(ROOT .. '/fxmanifest.lua', 't', setmetatable({}, { __index = function(_, k) return function(v) M[k] = v return function() end end end })))()
for _, l in ipairs({ M.shared_scripts, M.server_scripts }) do for _, f in ipairs(l) do if f:sub(1, 1) ~= '@' then assert(loadfile(ROOT .. '/' .. f))() end end end
local n, bad, names = 0, 0, {}
for i = 2, #arg do
    local h = assert(io.open(arg[i])) local list = json.decode(h:read('a')) h:close()
    for _, r in ipairs(list) do
        n = n + 1 names[r.name] = true
        local c = Core.Callbacks[r.name]
        local ok, why if c then ok, why = V.clean(c.opts.args, r.args or {}) end
        if not ok then bad = bad + 1 io.write(('  refused: %s %s (%s)\n'):format(r.name, json.encode(r.args), tostring(c and why or 'unknown'))) end
    end
end
local k = 0 for _ in pairs(names) do k = k + 1 end
io.write(('%d requests of %d kinds, %d refused\n'):format(n, k, bad))
os.exit(bad == 0 and n > 0)
