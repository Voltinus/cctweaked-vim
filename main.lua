-- Run with: main [file]
local root = fs.getDir(shell.getRunningProgram())
local function module(name) return dofile(fs.combine(root, name .. ".lua")) end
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
