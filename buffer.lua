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
