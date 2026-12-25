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
