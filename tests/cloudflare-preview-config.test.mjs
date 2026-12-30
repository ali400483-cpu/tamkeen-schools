import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync,mkdtempSync,writeFileSync,rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';
import {execFileSync,spawnSync} from 'node:child_process';
const root=fileURLToPath(new URL('../',import.meta.url));
const expected=["index.html","teacher360-live-v3.js"].sort();
test('Worker preview configuration is static-only and keeps previews separate',()=>{
 const config=JSON.parse(readFileSync(join(root,'wrangler.jsonc'),'utf8'));
 assert.equal(config.name,"tamkeen-schools");
 assert.deepEqual(config.previews,{});
 assert.deepEqual(config.assets,{directory:'.'});
 for(const prohibited of ['routes','route','workers_dev','main','kv_namespaces','d1_databases','services','r2_buckets'])assert.equal(Object.hasOwn(config,prohibited),false,prohibited);
});
test('static asset allowlist cannot publish database, backend, tests or arbitrary files',()=>{
 const tmp=mkdtempSync(join(tmpdir(),'cf-preview-assets-'));
 try{
  execFileSync('git',['init','-q'],{cwd:tmp});
  writeFileSync(join(tmp,'.gitignore'),readFileSync(join(root,'.assetsignore'),'utf8'));
  const actual=execFileSync('git',['ls-tree','-r','--name-only','HEAD'],{cwd:root,encoding:'utf8'}).trim().split('\n').filter(Boolean);
  const prohibited=['database/private.sql','supabase/functions/x/index.ts','tests/private.html','backend-review/private.sql','docs/internal.md','wrangler.jsonc','.assetsignore','.github/workflows/x.yml','extra-file.html'];
  const paths=[...new Set([...actual,...prohibited,...expected])];
  const checked=spawnSync('git',['check-ignore','--no-index','--stdin'],{cwd:tmp,input:paths.join('\n')+'\n',encoding:'utf8'});
  assert.equal(checked.status,0,checked.stderr);
  const ignored=new Set(checked.stdout.trim().split('\n'));
  assert.deepEqual(paths.filter(p=>!ignored.has(p)).sort(),expected);
  for(const name of expected)assert.ok(actual.includes(name),'runtime asset missing: '+name);
 } finally {rmSync(tmp,{recursive:true,force:true});}
});
