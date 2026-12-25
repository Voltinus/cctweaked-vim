-- CC: Tweaked Vim, standalone build
local factories = {}
local loaded = {}
factories["buffer"] = function()
local Buffer = {}
Buffer.__index = Buffer

local function split(text)
    local lines = {}
    local start = 1
    while true do
        local stop = text:find("\n", start, true)
        if not stop then
            lines[#lines + 1] = text:sub(start)
            return lines
        end
        lines[#lines + 1] = text:sub(start, stop - 1)
        start = stop + 1
    end
end

function Buffer.new(text, path)
    text = (text or ""):gsub("\r\n", "\n"):gsub("\r", "\n")
    return setmetatable({ lines = split(text), path = path, saved = text, cached = text }, Buffer)
end

function Buffer:text()
    if not self.cached then self.cached = table.concat(self.lines, "\n") end
    return self.cached
end

function Buffer:isDirty()
    return self:text() ~= self.saved
end

function Buffer:markSaved()
    self.saved = self:text()
end

-- Positions are 1-based byte offsets. The end of a line is #line + 1.
function Buffer:insert(row, col, text)
    self.cached = nil
    local line = self.lines[row]
    col = math.max(1, math.min(col, #line + 1))
    text = text:gsub("\r\n", "\n"):gsub("\r", "\n")
    local parts = split(text)
    local before, after = line:sub(1, col - 1), line:sub(col)
    if #parts == 1 then
        self.lines[row] = before .. parts[1] .. after
        return row, col + #parts[1]
    end
    self.lines[row] = before .. parts[1]
    for i = 2, #parts do
        table.insert(self.lines, row + i - 1, parts[i])
    end
    local endRow = row + #parts - 1
    self.lines[endRow] = self.lines[endRow] .. after
    return endRow, #parts[#parts] + 1
end

function Buffer:backspace(row, col)
    self.cached = nil
    local line = self.lines[row]
    if col > 1 then
        self.lines[row] = line:sub(1, col - 2) .. line:sub(col)
        return row, col - 1
    end
    if row > 1 then
        local prev = self.lines[row - 1]
        self.lines[row - 1] = prev .. line
        table.remove(self.lines, row)
        return row - 1, #prev + 1
    end
    return row, col
end

function Buffer:delete(row, col)
    self.cached = nil
    local line = self.lines[row]
    if col <= #line then
        self.lines[row] = line:sub(1, col - 1) .. line:sub(col + 1)
    elseif row < #self.lines then
        self.lines[row] = line .. self.lines[row + 1]
        table.remove(self.lines, row + 1)
    end
    return row, col
end

return Buffer

end
factories["state"] = function()
local State = {}
State.__index = State

function State.new(buffer)
    return setmetatable({
        buffer = buffer, mode = "NORMAL", row = 1, col = 1,
        top = 1, left = 1, pending = "", command = "", message = "",
        ctrl = false, quit = false
    }, State)
end

function State:clamp()
    local lines = self.buffer.lines
    self.row = math.max(1, math.min(self.row, #lines))
    local limit = #lines[self.row] + (self.mode == "INSERT" and 1 or 0)
    self.col = math.max(1, math.min(self.col, math.max(1, limit)))
end

function State:insertMode(after)
    if after then self.col = math.min(self.col + 1, #self.buffer.lines[self.row] + 1) end
    self.mode = "INSERT"
    self:clamp()
end

function State:normalMode()
    if self.mode == "INSERT" then self.col = math.max(1, self.col - 1) end
    self.mode = "NORMAL"
    self.pending = ""
    self:clamp()
end

function State:viewport(width, height)
    if self.row < self.top then self.top = self.row end
    if self.row >= self.top + height then self.top = self.row - height + 1 end
    if self.col < self.left then self.left = self.col end
    if self.col >= self.left + width then self.left = self.col - width + 1 end
    self.top = math.max(1, self.top)
    self.left = math.max(1, self.left)
end

return State

end
factories["motions"] = function()
local Motions = {}

local function wordAt(lines, row, col)
    return (lines[row]:sub(col, col):match("[%w_]") ~= nil)
end

-- Traverse line boundaries without treating them as word characters.
local function nextPos(lines, row, col)
    if col < #lines[row] then return row, col + 1 end
    if row < #lines then return row + 1, 1 end
    return row, col
end

local function prevPos(lines, row, col)
    if col > 1 then return row, col - 1 end
    if row > 1 then return row - 1, math.max(1, #lines[row - 1]) end
    return row, col
end

local function same(a, b, c, d) return a == c and b == d end

function Motions.apply(state, key, count)
    local lines = state.buffer.lines
    local row, col = state.row, state.col
    local explicitCount = count
    count = math.min(count or 1, 100000)
    if key == "gg" then row, col = count, 1
    elseif key == "G" then row, col = explicitCount or #lines, 1
    else
        for _ = 1, count do
            if key == "h" then col = math.max(1, col - 1)
            elseif key == "l" then col = math.min(math.max(1, #lines[row]), col + 1)
            elseif key == "j" then row = math.min(#lines, row + 1)
            elseif key == "k" then row = math.max(1, row - 1)
            elseif key == "0" then col = 1
            elseif key == "^" then col = (lines[row]:find("%S") or 1)
            elseif key == "$" then col = math.max(1, #lines[row])
            elseif key == "w" then
                local oldRow, oldCol
                if wordAt(lines, row, col) then
                    repeat
                        oldRow, oldCol = row, col
                        row, col = nextPos(lines, row, col)
                    until not wordAt(lines, row, col) or same(oldRow, oldCol, row, col)
                end
                while not wordAt(lines, row, col) do
                    oldRow, oldCol = row, col
                    row, col = nextPos(lines, row, col)
                    if same(oldRow, oldCol, row, col) then break end
                end
            elseif key == "b" then
                row, col = prevPos(lines, row, col)
                while not wordAt(lines, row, col) do
                    local r, c = prevPos(lines, row, col)
                    if same(row, col, r, c) then break end
                    row, col = r, c
                end
                while col > 1 and wordAt(lines, row, col - 1) do col = col - 1 end
            elseif key == "e" then
                local r, c = nextPos(lines, row, col)
                row, col = r, c
                while not wordAt(lines, row, col) do
                    r, c = nextPos(lines, row, col)
                    if same(row, col, r, c) then break end
                    row, col = r, c
                end
                while col < #lines[row] and wordAt(lines, row, col + 1) do col = col + 1 end
            end
            col = math.min(col, math.max(1, #lines[row]))
        end
    end
    state.row, state.col = row, col
    state:clamp()
end

return Motions

end
factories["commands"] = function()
local Commands = {}

function Commands.open(path)
    if not path or path == "" then return "", nil end
    if not fs.exists(path) then return "", path end
    if fs.isDir(path) then return nil, "To katalog: " .. path end
    local handle, err = fs.open(path, "r")
    if not handle then return nil, err or "Could not open file" end
    local ok, content = pcall(handle.readAll)
    handle.close()
    if not ok then return nil, tostring(content) end
    return content or "", path
end

function Commands.save(buffer, path)
    path = path or buffer.path
    if not path or path == "" then return false, "Provide a filename: :w file" end
    if fs.isDir(path) then return false, "To katalog: " .. path end
    local ok, err = pcall(function()
        local handle, openErr = fs.open(path, "w")
        if not handle then error(openErr or "Could not open file", 0) end
        local written, writeErr = pcall(handle.write, buffer:text())
        local closed, closeErr = pcall(handle.close)
        if not written then error(writeErr, 0) end
        if not closed then error(closeErr, 0) end
    end)
    if not ok then return false, tostring(err) end
    buffer.path = path
    buffer:markSaved()
    return true, "Zapisano " .. path
end

function Commands.execute(state, command)
    local name, arg = command:match("^%s*(%S+)%s*(.-)%s*$")
    local buffer = state.buffer
    if not name then return end
    if name == "w" or name == "wq" or name == "x" then
        if name == "x" and not buffer:isDirty() and buffer.path and arg == "" then
            state.quit = true
            return
        end
        local ok, message = Commands.save(buffer, arg ~= "" and arg or nil)
        state.message = message
        if ok and (name == "wq" or name == "x") then state.quit = true end
    elseif name == "q" and arg == "" then
        if buffer:isDirty() then state.message = "Unsaved changes. Use :w or :q!"
        else state.quit = true end
    elseif name == "q!" and arg == "" then
        state.quit = true
    else
        state.message = "Nieznane polecenie: " .. name
    end
end

return Commands

end
factories["render"] = function()
local Render = {}
Render.version = "v.0.0.1"

local function clipped(text, width)
    return text:sub(1, math.max(0, width))
end

function Render.draw(state, terminal)
    local width, height = terminal.getSize()
    local body = math.max(0, height - 2)
    state:viewport(math.max(1, width), math.max(1, body))
    terminal.setCursorBlink(false)
    terminal.setBackgroundColor(colors.black)
    terminal.setTextColor(colors.white)
    terminal.clear()
    for screenRow = 1, body do
        local line = state.buffer.lines[state.top + screenRow - 1]
        terminal.setCursorPos(1, screenRow)
        if line then
            terminal.write(clipped(line:sub(state.left):gsub("\t", " "), width))
        else
            terminal.setTextColor(colors.gray)
            terminal.write("~")
            terminal.setTextColor(colors.white)
        end
    end
    if height >= 2 then
        terminal.setCursorPos(1, height - 1)
        terminal.setBackgroundColor(colors.gray)
        terminal.setTextColor(colors.white)
        local path = state.buffer.path or "[No Name]"
        local status = state.mode .. " " .. path .. (state.buffer:isDirty() and " [+]" or "")
            .. " " .. state.row .. ":" .. state.col
        terminal.write(clipped(status .. string.rep(" ", width), width))
    end
    terminal.setBackgroundColor(colors.black)
    terminal.setTextColor(colors.white)
    terminal.setCursorPos(1, height)
    local bottom = state.mode == "COMMAND" and (":" .. state.command) or state.message
    local version = clipped(Render.version, width)
    local bottomWidth = width - #version
    terminal.write(clipped(bottom or "", bottomWidth))
    terminal.setCursorPos(bottomWidth + 1, height)
    terminal.write(version)
    if state.mode == "COMMAND" then
        terminal.setCursorPos(math.max(1, math.min(math.max(1, bottomWidth), #state.command + 2)), height)
    elseif body > 0 then
        local cursorX = math.min(width, state.col - state.left + 1)
        local cursorY = math.max(1, math.min(body, state.row - state.top + 1))
        local line = state.buffer.lines[state.row] or ""
        local cursorChar = line:sub(state.col, state.col)
        if cursorChar == "" or cursorChar == "\t" then cursorChar = " " end
        terminal.setCursorPos(cursorX, cursorY)
        terminal.setBackgroundColor(colors.white)
        terminal.setTextColor(colors.black)
        terminal.write(cursorChar)
        terminal.setCursorPos(cursorX, cursorY)
    end
    terminal.setCursorBlink(state.mode == "INSERT" or state.mode == "COMMAND")
end

return Render

end
local function module(name)
  if not loaded[name] then loaded[name] = assert(factories[name])() end
  return loaded[name]
end
-- Run with: main [file]
local Buffer = module("buffer")
local State = module("state")
local Motions = module("motions")
local Commands = module("commands")
local Render = module("render")

local args = { ... }
if args[1] == "-v" or args[1] == "--version" then
    print(Render.version)
    return
end
local content, path = Commands.open(args[1])
if content == nil then printError(path); return end
local state = State.new(Buffer.new(content, path))
local terminal = term.current()
local oldFg, oldBg = terminal.getTextColor(), terminal.getBackgroundColor()
local oldX, oldY = terminal.getCursorPos()
local oldBlink = terminal.getCursorBlink()
local chordTimer, chordPending = nil, false
local count = ""

local function insert(text)
    state.row, state.col = state.buffer:insert(state.row, state.col, text)
end

local function flushChord()
    if chordPending then
        chordPending, chordTimer = false, nil
        insert("j")
    end
end

local function normal()
    flushChord()
    state:normalMode()
    count = ""
end

local function normalChar(char)
    if char:match("%d") and (char ~= "0" or count ~= "") then
        count = (count .. char):sub(1, 5)
        return
    end
    local n = count ~= "" and tonumber(count) or nil
    count = ""
    if state.pending == "g" then
        state.pending = ""
        if char == "g" then Motions.apply(state, "gg", n) end
        return
    end
    if char == "g" then
        state.pending = "g"
        count = n and tostring(n) or ""
    elseif char == "i" or char == "a" then
        state:insertMode(char == "a")
    elseif char == ":" then
        state.mode, state.command = "COMMAND", ""
    elseif char:match("^[hjklwbe0^$G]$") then
        Motions.apply(state, char, n)
    end
end

local function onChar(char)
    if state.mode == "NORMAL" then
        normalChar(char)
    elseif state.mode == "COMMAND" then
        state.command = state.command .. char
    elseif state.mode == "INSERT" then
        if chordPending then
            if char == "j" or char == "k" then
                chordPending, chordTimer = false, nil
                state:normalMode()
                return
            end
            flushChord()
        end
        if char == "j" then
            chordPending = true
            chordTimer = os.startTimer(0.25)
        else insert(char) end
    end
end

local function onKey(key)
    if key == keys.leftCtrl or key == keys.rightCtrl then state.ctrl = true; return end
    if state.ctrl and key == keys.leftBracket then
        if state.mode == "COMMAND" then state.mode, state.command = "NORMAL", ""
        else normal() end
        return
    end
    if state.mode == "COMMAND" then
        if key == keys.enter or key == keys.numPadEnter then
            local command = state.command
            state.mode, state.command, state.message = "NORMAL", "", ""
            Commands.execute(state, command)
        elseif key == keys.backspace then state.command = state.command:sub(1, -2) end
        return
    end
    if state.mode == "INSERT" then
        if key == keys.enter or key == keys.numPadEnter or key == keys.backspace
            or key == keys.delete or key == keys.left or key == keys.right
            or key == keys.up or key == keys.down or key == keys.tab
            or key == keys.home or key == keys["end"] then flushChord() end
        if key == keys.enter or key == keys.numPadEnter then insert("\n")
        elseif key == keys.tab then insert("    ")
        elseif key == keys.backspace then
            state.row, state.col = state.buffer:backspace(state.row, state.col)
        elseif key == keys.delete then
            state.row, state.col = state.buffer:delete(state.row, state.col)
        elseif key == keys.left then state.col = state.col - 1
        elseif key == keys.right then state.col = state.col + 1
        elseif key == keys.up then state.row = state.row - 1
        elseif key == keys.down then state.row = state.row + 1
        elseif key == keys.home then state.col = 1
        elseif key == keys["end"] then state.col = #state.buffer.lines[state.row] + 1 end
        state:clamp()
    elseif state.mode == "NORMAL" then
        local directions = {
            [keys.left] = "h", [keys.right] = "l", [keys.up] = "k", [keys.down] = "j"
        }
        if directions[key] then Motions.apply(state, directions[key]) end
        if key == keys.home then Motions.apply(state, "0")
        elseif key == keys["end"] then Motions.apply(state, "$") end
    end
end

local function run()
    Render.draw(state, terminal)
    while not state.quit do
        local event, a, b, c = os.pullEventRaw()
        if event == "terminate" then break
        elseif event == "key" then onKey(a)
        elseif event == "key_up" and (a == keys.leftCtrl or a == keys.rightCtrl) then
            state.ctrl = false
        elseif event == "char" then onChar(a)
        elseif event == "paste" then
            if state.mode == "INSERT" then flushChord(); insert(a); state:clamp()
            elseif state.mode == "NORMAL" then
                state:insertMode(false)
                insert(a)
                state:normalMode()
            elseif state.mode == "COMMAND" then
                state.command = state.command .. a:gsub("[\r\n]", "")
            end
        elseif event == "timer" and chordPending and a == chordTimer then flushChord()
        elseif event == "mouse_click" and state.mode == "INSERT" then
            local width, height = terminal.getSize()
            if b <= width and c == height - 1 then normal() end
        end
        if not state.quit then Render.draw(state, terminal) end
    end
end

local ok, err = xpcall(run, function(e)
    return debug and debug.traceback and debug.traceback(tostring(e), 2) or tostring(e)
end)
terminal.setTextColor(oldFg)
terminal.setBackgroundColor(oldBg)
terminal.setCursorPos(oldX, oldY)
terminal.setCursorBlink(oldBlink)
if not ok then printError(err) end
