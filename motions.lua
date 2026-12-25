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
