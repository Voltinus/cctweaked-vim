local Commands = {}

function Commands.open(path)
    if not path or path == "" then return "", nil end
    if not fs.exists(path) then return "", path end
    if fs.isDir(path) then return nil, "To katalog: " .. path end
    local handle, err = fs.open(path, "r")
    if not handle then return nil, err or "Nie można otworzyć pliku" end
    local ok, content = pcall(handle.readAll)
    handle.close()
    if not ok then return nil, tostring(content) end
    return content or "", path
end

function Commands.save(buffer, path)
    path = path or buffer.path
    if not path or path == "" then return false, "Podaj nazwę pliku: :w plik" end
    if fs.isDir(path) then return false, "To katalog: " .. path end
    local ok, err = pcall(function()
        local handle, openErr = fs.open(path, "w")
        if not handle then error(openErr or "Nie można otworzyć pliku", 0) end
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
        if buffer:isDirty() then state.message = "Niezapisane zmiany. Użyj :w lub :q!"
        else state.quit = true end
    elseif name == "q!" and arg == "" then
        state.quit = true
    else
        state.message = "Nieznane polecenie: " .. name
    end
end

return Commands
