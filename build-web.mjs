import fs from 'node:fs/promises';
import path from 'node:path';
import {spawnSync} from 'node:child_process';

const root = process.cwd();
const game = path.join(root, 'game');
const qa = process.argv.includes('--qa');
const web = path.join(root,qa ? '.build/qa-web' : 'web');
const godot = process.env.GODOT_BIN || (process.platform === 'win32' ? 'D:/Create/Godot/Godot_v4.7.2-stable_win64_console.exe' : path.join(root, '.build/Godot_v4.7.2-stable_linux.x86_64'));
const run = (args) => {
  const result = spawnSync(godot, args, {cwd: root, stdio: 'inherit'});
  if (result.error) throw result.error;
  if (result.status !== 0) throw new Error(`Godot failed (${result.status}): ${args.join(' ')}`);
};
await fs.mkdir(path.join(root, '.build'), {recursive:true});
await fs.mkdir(path.join(web, 'single'), {recursive:true});
await fs.mkdir(path.join(web, 'threaded'), {recursive:true});
for (const name of ['web_nothreads_release.zip', 'web_dlink_release.zip']) await fs.access(path.join(game, 'export-templates', name));
if (!process.argv.includes('--reuse-packed')) {
  run(['--headless','--editor','--path',game,'--import']);
  run(['--headless','--path',game,'--script','res://atlas_integration/pack_sheets.gd']);
}
const sheets = path.join(game,'assets/atlas_integration');
const index = JSON.parse(await fs.readFile(path.join(sheets,'packed/index.json'),'utf8'));
const clips = (await fs.readdir(sheets)).filter(f => f.includes('--') && f.endsWith('.png'));
if (!clips.length || clips.some(f => !index[f.slice(0,-4)])) throw Error('Incomplete packed atlas');
const bins = new Set(Object.values(index).map(row=>row[0]+'.bin'));
for (const bin of bins) await fs.access(path.join(sheets,'packed',bin));
const stage = await fs.mkdtemp(path.join(root,'.build','web-stage-'));
await fs.cp(game,stage,{recursive:true,filter:source => {
  if (['.godot','export-templates','artifacts'].includes(path.relative(game,source))) return false;
  if (path.dirname(source)===path.join(sheets,'packed') && source.endsWith('.bin')) return bins.has(path.basename(source));
  if (path.dirname(source)===sheets && path.basename(source).includes('--')) return false;
  return true;
}});
const project = path.join(stage,'project.godot');
let config = await fs.readFile(project,'utf8');
if (!config.includes('config/custom_user_dir_name=')) config=config.replace('config/name="Microcosm — Immune Friends"', 'config/name="Microcosm — Animation Preview"\nconfig/use_custom_user_dir=true\nconfig/custom_user_dir_name="Microcosm-Animation-Preview"');
if (qa) config=config.replace('res://main.tscn','res://tests/test_worker_lifecycle_web.tscn').replace('Microcosm-Animation-Preview','Microcosm-Animation-QA');
await fs.writeFile(project,config);
const preset=path.join(stage,'export_presets.cfg');
let text=await fs.readFile(preset,'utf8');
if (qa) text=text.replace('tests/*,','');
await fs.writeFile(preset,text);
await fs.mkdir(path.join(stage,'export-templates'),{recursive:true});
for (const name of ['web_nothreads_release.zip','web_dlink_release.zip']) await fs.copyFile(path.join(game,'export-templates',name),path.join(stage,'export-templates',name));
run(['--headless','--editor','--path',stage,'--import']);
if (!qa) run(['--headless','--path',stage,'--export-release','Web',path.join(web,'single/index.html')]);
await fs.copyFile(path.join(stage,'native/core.gdextension.in'),path.join(stage,'native/core.gdextension'));
text = text.replace('web_nothreads_release.zip','web_dlink_release.zip').replace('variant/extensions_support=false','variant/extensions_support=true').replace('variant/thread_support=false','variant/thread_support=true');
await fs.writeFile(preset,text);
run(['--headless','--editor','--path',stage,'--import']);
run(['--headless','--path',stage,'--export-release','Web',path.join(web,'threaded/index.html')]);
for (const [source,target] of [['launcher.html','index.html'],['launcher.js','launcher.js'],['isolation-sw.js','isolation-sw.js']]) await fs.copyFile(path.join(game,'web',source),path.join(web,target));
for (const variant of qa ? ['threaded'] : ['threaded','single']) {
  for (const file of ['index.html','index.js','index.wasm','index.pck']) await fs.access(path.join(web,variant,file));
}
await fs.access(path.join(web,'threaded/core_kernel.wasm'));
console.log(qa ? 'Threaded QA build created.' : 'Web builds created: threaded and single-thread fallback.');
