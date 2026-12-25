-- Simulate a CC session. Run from the project root.
local files = {}
fs = {
    getDir = function() return "" end,
    combine = function(_, name) return name end,
    exists = function(path) return files[path] ~= nil end,
    isDir = function() return false end,
    open = function(path)
        return {
            write = function(value) files[path] = value end,
            close = function() end
        }
    end
}
shell = { getRunningProgram = function() return "main.lua" end }
colors = { black = 1, white = 2, gray = 3 }
keys = {
    leftCtrl = 1, rightCtrl = 2, leftBracket = 3, enter = 4, numPadEnter = 5,
    backspace = 6, delete = 7, left = 8, right = 9, up = 10, down = 11, tab = 12
}
local terminal = {
    getSize = function() return 20, 6 end,
    getTextColor = function() return 2 end,
    getBackgroundColor = function() return 1 end,
    getCursorPos = function() return 1, 1 end,
    getCursorBlink = function() return false end,
    setCursorBlink = function() end, setBackgroundColor = function() end,
    setTextColor = function() end, clear = function() end,
    setCursorPos = function(x, y)
        assert(x >= 1 and x <= 20 and y >= 1 and y <= 6, "cursor outside screen")
    end,
    write = function() end
}
term = { current = function() return terminal end }
local events = {
    {"char", "i"}, {"char", "h"}, {"char", "i"},
    {"key", keys.enter}, {"char", "x"},
    {"key", keys.leftCtrl}, {"key", keys.leftBracket},
    {"key_up", keys.leftCtrl},
    {"char", ":"}, {"char", "w"}, {"char", "q"}, {"key", keys.enter}
}
local index = 0
os.pullEventRaw = function()
    index = index + 1
    local event = assert(events[index], "unexpected event request")
    return table.unpack(event)
end
os.startTimer = function() return 1 end
printError = function(err) error(err) end
assert(loadfile((arg and arg[1]) or "main.lua"))("sample.lua")
assert(files["sample.lua"] == "hi\nx", "unexpected saved text")
print("OK: simulated edit and save")
