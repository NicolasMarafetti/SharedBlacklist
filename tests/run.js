// Tests hors du jeu : charge les fichiers de l'add-on dans une machine Lua
// (fengari) avec des API WoW simulées.
//   cd tests && npm install && npm test
const fs = require('fs');
const path = require('path');
const { lua, lauxlib, lualib, to_luastring } = require('fengari');

const addon = path.join(__dirname, '..');
const toc = fs.readFileSync(path.join(addon, 'SharedBlacklist.toc'), 'utf8');
const files = toc.split(/\r?\n/).filter((l) => l.endsWith('.lua'));

let failed = false;
for (const test of ['logic.lua', 'smoke.lua']) {
  const L = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(L);
  lua.lua_newtable(L);
  for (const f of files) {
    lua.lua_pushstring(L, to_luastring(f));
    lua.lua_pushstring(L, to_luastring(fs.readFileSync(path.join(addon, f), 'utf8')));
    lua.lua_settable(L, -3);
  }
  lua.lua_setglobal(L, to_luastring('FILES'));
  console.log(`== ${test}`);
  const st = lauxlib.luaL_dostring(L, to_luastring(fs.readFileSync(path.join(__dirname, test), 'utf8')));
  if (st !== 0) {
    console.log('ERROR:', lua.lua_tojsstring(L, -1));
    failed = true;
  }
}
process.exit(failed ? 1 : 0);
