# CC: Tweaked Vim

A modular Vim-style editor for CC: Tweaked computers. The current version
covers the basic MVP. See `todo.txt` for the development plan.

## Running

Place `main.lua`, `buffer.lua`, `state.lua`, `motions.lua`, `commands.lua`, and
`render.lua` in the same directory on the computer. Run `main file.lua`, or
run `main` to edit an unnamed buffer.

Build a standalone file with Node.js by running `node build.js`. Copy the
resulting `ccvim.lua` to the game and run `ccvim file.lua`. An optional output
path can be passed to the build script.

## Controls

- NORMAL: `h j k l`, arrow keys, `w b e`, `0 ^ $`, `gg G`. Motions accept a
  count, for example `3j` or `12G`. Home moves to the start of the line and
  End to its last character.
- Press `i` to insert before the cursor or `a` to insert after it. Leave
  INSERT with Ctrl+[; quick `jj` or `jk`; or click the status bar. A lone `j`
  is inserted after a short delay. Home and End move to the start and end of
  the current line. Ctrl+V pastes in NORMAL and INSERT. CC: Tweaked currently
  sends only the first line when the system clipboard contains multiple lines,
  so multi-line paste is limited by the platform. Ctrl+[ depends on the client.
- `:` opens the command line. Enter runs a command; Ctrl+[ cancels it.
- `:w` saves, `:w file` saves to a path, `:q` closes a clean buffer, `:q!`
  discards changes, `:wq` saves and closes, and `:x` saves changes and closes.
  A save error leaves the editor open.
- The current version is displayed in the bottom-right corner.
- Run `ccvim -v` or `ccvim --version` to print the version and exit.

## Scope and limitations

Text is stored as lines and indexed by byte. CRLF line endings are normalized
to LF. Tabs display as one space; pressing Tab inserts four spaces. Visual
mode, operators, undo/redo, search, and peripheral integrations are not
implemented yet. Saving uses `fs.open` in `w` mode, so a failure during save
may leave a partial file. Ctrl+T interrupts the session and may lose changes.

## Tests

Run `lua test.lua` from the project directory with Lua 5.2 or newer. Tests
cover buffer logic, motions, viewport, and commands using a mock fs API. In
game, check keyboard input, the status bar, paste, saving, and the small Pocket
Computer screen. Modules currently load with `dofile`.

Inspirations: Walcriz/cctweaked-vi and `edit.lua` from CC: Tweaked.
