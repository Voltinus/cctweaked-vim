-- Run from the project root with Lua 5.2+ or a compatible runtime.
local Buffer = dofile("buffer.lua")
local State = dofile("state.lua")
local Motions = dofile("motions.lua")
local Commands = dofile("commands.lua")
local passed = 0
local function test(name, fn)
    local ok, err = pcall(fn)
    if not ok then error(name .. ": " .. tostring(err), 0) end
    passed = passed + 1
end
local function eq(actual, expected)
    assert(actual == expected, "expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

test("empty buffer and multiline insertion", function()
    local b = Buffer.new("")
    local r, c = b:insert(1, 1, "ab\r\ncd")
    eq(b:text(), "ab\ncd"); eq(r, 2); eq(c, 3)
    r, c = b:backspace(2, 1)
    eq(b:text(), "abcd"); eq(r, 1); eq(c, 3)
    b:delete(1, 3); eq(b:text(), "abd")
end)
test("dirty follows saved content", function()
    local b = Buffer.new("a\n")
    b:insert(1, 2, "b"); assert(b:isDirty())
    b:backspace(1, 3); assert(not b:isDirty())
    b:insert(1, 2, "c"); b:markSaved(); assert(not b:isDirty())
end)
test("delete joins lines and preserves trailing newline", function()
    local b = Buffer.new("a\nb\n")
    b:delete(1, 2); eq(b:text(), "ab\n")
    b:delete(2, 1); eq(b:text(), "ab\n")
end)
test("motions and clamping", function()
    local s = State.new(Buffer.new("one two\n\nthree"))
    Motions.apply(s, "w"); eq(s.row, 1); eq(s.col, 5)
    Motions.apply(s, "w"); eq(s.row, 3); eq(s.col, 1)
    Motions.apply(s, "b"); eq(s.row, 1); eq(s.col, 5)
    Motions.apply(s, "G"); eq(s.row, 3)
    Motions.apply(s, "gg", 2); eq(s.row, 2)
    Motions.apply(s, "G", 999); eq(s.row, 3)
    s:insertMode(true); eq(s.col, 2)
    s:normalMode(); eq(s.col, 1)
end)
test("viewport tracks cursor", function()
    local s = State.new(Buffer.new("123456789\na\nb\nc"))
    s.row, s.col = 4, 1
    s:viewport(3, 2); eq(s.top, 3)
    s.row, s.col = 1, 8
    s:viewport(3, 2); eq(s.top, 1); eq(s.left, 6)
end)

local files = {}
fs = {
    exists = function(p) return files[p] ~= nil end,
    isDir = function(p) return p == "dir" end,
    open = function(p, mode)
        if p == "denied" then return nil, "denied" end
        if mode == "r" then
            return { readAll = function() return files[p] end, close = function() end }
        end
        return {
            write = function(value) files[p] = value end,
            close = function() end
        }
    end
}
test("save and quit protection", function()
    local s = State.new(Buffer.new("old", "file"))
    s.buffer:insert(1, 4, "!")
    Commands.execute(s, "q"); assert(not s.quit)
    Commands.execute(s, "wq denied"); assert(not s.quit); assert(s.buffer:isDirty())
    Commands.execute(s, "wq"); assert(s.quit); eq(files.file, "old!")
    assert(not s.buffer:isDirty())
end)
test("force quit and unnamed save", function()
    local s = State.new(Buffer.new(""))
    Commands.execute(s, "w"); assert(not s.quit); eq(s.buffer.path, nil)
    s.buffer:insert(1, 1, "x")
    Commands.execute(s, "q!"); assert(s.quit)
end)
print("OK: " .. passed .. " tests")
