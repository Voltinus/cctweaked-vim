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
