// Lua 5.1 : 200 variables locales actives par fonction, 60 upvalues par fonction.
const fs=require('fs'),path=require('path'),luaparse=require('luaparse');
const addonDir = path.join(__dirname, '..');
const list = process.argv.length > 2 ? process.argv.slice(2)
  : fs.readFileSync(path.join(addonDir, 'SharedBlacklist.toc'), 'utf8').split(/\r?\n/).filter((l) => l.endsWith('.lua')).map((l) => path.join(addonDir, l));
for (const f of list) {
  const ast=luaparse.parse(fs.readFileSync(f,'utf8'),{luaVersion:'5.1'});
  let maxLocals=0,maxUp=0;
  function fn(body, params, outer) {
    // outer: Set de noms visibles des fonctions englobantes
    const declared=new Set(params); let count=params.length; const ups=new Set();
    function visitBlock(stmts, scope) {
      const local=new Set(scope);
      for (const s of stmts) visit(s, local);
    }
    function use(name, scope){ if(!scope.has(name) && outer.has(name)) ups.add(name); }
    function visit(n, scope) {
      if (!n || typeof n!=='object') return;
      if (Array.isArray(n)) { n.forEach(x=>visit(x,scope)); return; }
      if (n.type==='FunctionDeclaration') {
        if (n.identifier && n.isLocal) { scope.add(n.identifier.name); count++; }
        else if (n.identifier) visit(n.identifier, scope);
        const inner=new Set([...outer,...scope]);
        const r=fn(n.body, n.parameters.map(p=>p.name||'...'), inner);
        r.forEach(u=>use(u,scope));
        return;
      }
      if (n.type==='LocalStatement') { n.init.forEach(x=>visit(x,scope)); n.variables.forEach(v=>{scope.add(v.name);count++;}); return; }
      if (n.type==='Identifier') { use(n.name, scope); return; }
      if (n.type==='ForNumericStatement'||n.type==='ForGenericStatement') {
        const inner=new Set(scope); (n.variables||[n.variable]).forEach(v=>inner.add(v.name));
        visit(n.start,scope);visit(n.end,scope);visit(n.step,scope);visit(n.iterators,scope);
        n.body.forEach(x=>visit(x,inner)); return;
      }
      for (const [k,v] of Object.entries(n)) { if (k==='type'||k==='loc'||k==='range') continue;
        if ((n.type==='MemberExpression'&&k==='identifier')||(n.type==='TableKeyString'&&k==='key')) continue;
        if (k==='body' && Array.isArray(v) && n.type!=='Chunk') { const inner=new Set(scope); v.forEach(x=>visit(x,inner)); }
        else visit(v,scope); }
    }
    visitBlock(body, declared);
    maxLocals=Math.max(maxLocals,count); maxUp=Math.max(maxUp,ups.size);
    return ups;
  }
  fn(ast.body, ['...'], new Set());
  console.log(path.basename(f).padEnd(16), 'locales max', maxLocals, '(limite 200)  upvalues max', maxUp, '(limite 60)');
}
