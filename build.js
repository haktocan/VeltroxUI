// VeltroxUI bundler: packs src/**/*.lua into a single dist/main.lua
// Usage: node build.js            (build + syntax check)
//        node build.js --check     (syntax check only)
const fs = require("fs");
const path = require("path");

const ROOT = __dirname;
const SRC = path.join(ROOT, "src");
const DIST = path.join(ROOT, "dist");
const OUT = path.join(DIST, "main.lua");
const pkg = JSON.parse(fs.readFileSync(path.join(ROOT, "package.json"), "utf8"));

function walk(dir) {
  return fs.readdirSync(dir, { withFileTypes: true }).flatMap((e) => {
    const p = path.join(dir, e.name);
    return e.isDirectory() ? walk(p) : e.name.endsWith(".lua") ? [p] : [];
  });
}

const files = walk(SRC).sort();
const modules = files.map((file) => ({
  name: path.relative(SRC, file).replace(/\\/g, "/").replace(/\.lua$/, ""),
  file,
  source: fs.readFileSync(file, "utf8").replace(/^﻿/, ""),
}));

// --- syntax check (Lua 5.1 grammar subset of Luau, via luaparse) -------------
let luaparse = null;
try { luaparse = require("luaparse"); } catch { /* optional */ }

function check(name, code) {
  if (!luaparse) return true;
  try {
    // Lua strings are byte strings: feed UTF-8 bytes as latin1 code units
    luaparse.parse(Buffer.from(code, "utf8").toString("latin1"), { luaVersion: "5.1", comments: false, encodingMode: "pseudo-latin1" });
    return true;
  } catch (e) {
    console.error(`  ✗ ${name}: ${e.message}`);
    return false;
  }
}

// --- require graph check ------------------------------------------------------
const names = new Set(modules.map((m) => m.name));
let ok = true;
for (const m of modules) {
  if (!check(m.name, m.source)) ok = false;
  for (const match of m.source.matchAll(/require\(\s*"([^"]+)"\s*\)/g)) {
    if (!names.has(match[1])) {
      console.error(`  ✗ ${m.name}: unknown module "${match[1]}"`);
      ok = false;
    }
  }
}
if (!names.has("init")) { console.error("  ✗ missing src/init.lua"); ok = false; }

// the showcase script ships too: check it with the same parser
const examplePath = path.join(__dirname, "Example.lua");
if (fs.existsSync(examplePath) && !check("Example.lua", fs.readFileSync(examplePath, "utf8"))) ok = false;

if (process.argv.includes("--check")) {
  console.log(ok ? `✓ ${modules.length} modules OK` : "✗ check failed");
  process.exit(ok ? 0 : 1);
}

// --- bundle ------------------------------------------------------------------
const header = `--[[
  VeltroxUI v${pkg.version} — modern Roblox UI library
  Bundled ${new Date().toISOString().slice(0, 10)} from ${modules.length} modules. Do not edit; edit src/ and run \`node build.js\`.
]]
local __VMODULES, __VCACHE, __VLOADING = {}, {}, {}
local function __vrequire(name)
	local cached = __VCACHE[name]
	if cached ~= nil then return cached end
	local loader = __VMODULES[name]
	if not loader then error("[VeltroxUI] module not found: " .. tostring(name), 2) end
	if __VLOADING[name] then error("[VeltroxUI] circular require: " .. tostring(name), 2) end
	__VLOADING[name] = true
	local result = loader(__vrequire)
	__VLOADING[name] = nil
	if result == nil then result = true end
	__VCACHE[name] = result
	return result
end
`;

const body = modules
  .map((m) => `__VMODULES[${JSON.stringify(m.name)}] = function(require)\n${m.source.trimEnd()}\nend\n`)
  .join("\n");

const bundle = `${header}\n${body}\nreturn __vrequire("init")\n`;

if (!check("dist/main.lua", bundle)) ok = false;
if (!ok) {
  console.error("✗ build failed");
  process.exit(1);
}
fs.mkdirSync(DIST, { recursive: true });
fs.writeFileSync(OUT, bundle, "utf8");
const kb = (Buffer.byteLength(bundle) / 1024).toFixed(1);
console.log(`✓ ${modules.length} modules → dist/main.lua (${kb} KB)${luaparse ? ", syntax OK" : " (luaparse missing: syntax not checked)"}`);
