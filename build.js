// Build with Node.js: node build.js [output.lua]
const fs = require("node:fs");
const path = require("node:path");
const root = __dirname;
const modules = ["buffer", "state", "motions", "commands", "render"];
let out = "-- CC: Tweaked Vim, standalone build\nlocal factories = {}\nlocal loaded = {}\n";
for (const name of modules) {
    const source = fs.readFileSync(path.join(root, name + ".lua"), "utf8");
    out += "factories[" + JSON.stringify(name) + "] = function()\n" + source + "\nend\n";
}
out += "local function module(name)\n" +
    "  if not loaded[name] then loaded[name] = assert(factories[name])() end\n" +
    "  return loaded[name]\nend\n";
const main = fs.readFileSync(path.join(root, "main.lua"), "utf8");
const bootstrap = 'local root = fs.getDir(shell.getRunningProgram())\n' +
    'local function module(name) return dofile(fs.combine(root, name .. ".lua")) end\n';
if (!main.includes(bootstrap)) throw new Error("Could not find module initialization");
out += main.replace(bootstrap, "");
const destination = path.resolve(process.argv[2] || path.join(root, "ccvim.lua"));
fs.writeFileSync(destination, out);
console.log(destination);
