// Run checks and terrain generation in a separate Godot project. No exports.
const fs = require('node:fs'), path = require('node:path'), cp = require('node:child_process')
const root = path.resolve(__dirname,'..')
const cache = path.join(root,'.godot','map-studio')
const project = path.join(cache,'outputs')
const [godot,mode,x,y] = process.argv.slice(2)
const status = message => fs.writeFileSync(path.join(cache,'status.txt'),message)
const env = {...process.env, APPDATA:path.join(cache,'profile'), XDG_DATA_HOME:path.join(cache,'profile'), MAP_SEED:'407'}
const run = (bin,args,required) => {
 const task = cp.spawnSync(bin,args,{env,cwd:project,encoding:'utf8',windowsHide:true,timeout:360000})
 const report = task.stdout+'\n'+task.stderr
 fs.appendFileSync(path.join(cache,'checks.log'),report)
 const issue=report.split(/\r?\n/).find(s=>/ERROR:|^FAIL /.test(s))
 if(task.error || task.status!==0 || issue || (required && !report.includes(required)))
  throw Error(issue || task.error?.message || 'Check failed. See checks.log')
}
function generate(){
 fs.mkdirSync(project,{recursive:true})
 fs.mkdirSync(env.APPDATA,{recursive:true})
 fs.writeFileSync(path.join(cache,'checks.log'),'')
 status('Preparing a private test world…')
 for(const file of ['scripts','data','scenes','assets','project.godot','tools/banks.gd','tools/studio_play.gd','tools/terrain.cjs','tools/shore.cjs','tests/fixture.gd','tests/crossroads.gd','tests/progression.gd','.godot/imported','.godot/global_script_class_cache.cfg']){
  const src=path.join(root,file)
  if(fs.existsSync(src))fs.cpSync(src,path.join(project,file),{recursive:true})
 }
 fs.copyFileSync(path.join(cache,'candidate.txt'),path.join(project,'scripts/world_layout.gd'))
 const check=(file,pass)=>run(godot,['--headless','--fixed-fps','60','--script','res://'+file+'.gd','--quit-after','800'],pass)
 if(mode!=='play'){
  status('Checking trails, ridges and crossings…')
  check('tests/crossroads','PASS campfire')
  status('Checking access to the lab, vaults and bosses…')
  check('tests/progression','PASS vault state restored')
 }
 status('Drawing shores, trails and arenas…')
 check('tools/banks')
 run(process.execPath,['tools/terrain.cjs'])
 status('Importing terrain for playtesting…')
 run(godot,['--headless','--import'])
 if(mode==='play'){
  const child=cp.spawn(godot,['--path',project,'--script','res://tools/studio_play.gd','--',String(Number(x)||0),String(Number(y)||0),'--dev-tools'],{env,cwd:project,detached:true,stdio:'ignore'})
  child.unref()
  status('Done • Playtest opened near your view. Close the test game before your next run.')
 }else if(mode==='apply'){
  const files=['scripts/world_layout.gd','assets/woodlands.png',...Array.from({length:16},(_,i)=>`assets/land_${i>>2}_${i%4}.png`)]
  const backup=path.join(cache,'backup-'+Date.now())
  fs.mkdirSync(backup)
  for(const f of files)fs.copyFileSync(path.join(root,f),path.join(backup,path.basename(f)))
  try{
   for(const f of files)fs.copyFileSync(path.join(project,f),path.join(root,f))
   status('Updating game terrain…')
   const result=cp.spawnSync(godot,['--headless','--import'],{cwd:root,env,windowsHide:true,timeout:360000,encoding:'utf8'})
   if(result.status!==0 || /ERROR:/.test(result.stdout+result.stderr))throw Error('Godot could not import. Close other Godot editors and retry.')
  }catch(e){
   for(const f of files)fs.copyFileSync(path.join(backup,path.basename(f)),path.join(root,f))
   throw e
  }
  status('Done • Applied to the game. Start a new journey to use the layout.')
 }else status('Done • Checked successfully.')
}
try{generate()}catch(error){status('Stopped • '+error.message);process.exitCode=1}
