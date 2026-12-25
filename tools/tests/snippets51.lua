-- Each snippet the fake client saw (FF_SNIPPETS names the file it wrote them to), made into code as the game makes
-- it, by the game's own Lua: lua5.1 tools/tests/snippets51.lua <file>
-- luacheck: globals loadstring arg
local path = assert(arg[1], "the snippets file")
local file = assert(io.open(path, "rb"))
local n, bad = 0, 0
while true do
    local signature = file:read("*l")
    if not signature then break end
    local what = file:read("*l")
    local size = tonumber(file:read("*l"))
    local body = file:read(size)
    file:read(1)
    n = n + 1
    local made, err = loadstring("return function (" .. signature .. ") " .. body .. "\nend", what)
    if not made then
        bad = bad + 1
        print(("BAD %s [%s]: %s"):format(what, signature, tostring(err)))
    end
end
print(("SNIPPETS: %d made into code by %s, %d refused"):format(n, _VERSION, bad))
