'use strict';
// Rebuild the text index using only project sources. The --connect option
// touches drawing arguments, never state comparisons, saves or item IDs.
const fs = require('node:fs'), path = require('node:path');
const root = path.resolve(__dirname, '../project');
const target = path.join(root,'content/words.json');
const keys = new Map(), untouched = [];
const hook = 'preload("res://content/words.gd").display(';
const names = {arena:'竞技场',battle:'战斗与部署',bay:'整备间',review:'系统菜单',campaign:'战区地图',career:'生涯与主菜单',combat:'瞄准与射击',drive:'驾驶',impact:'受击',inspection:'防护分析',livery:'涂装',mill:'靶场',recovery:'战后与机库',t2:'配装',trace_optics:'观瞄',walker:'机体',yard:'堆场',parts:'部件与说明',scenes:'场景',scripts:'操作台',resources:'资源'};
const entry = (s,rel,line)=>{
  if(!s.trim() || !(/[一-龥]/.test(s)||(/[A-Z]{2}/.test(s)&&/^[\x20-\x7e·×°ⅠⅡⅢ]+$/.test(s)&&!s.includes('_')&&!s.includes('://')&&!s.includes('=')&&s.length<=150)))return;
  if(/^\s*(?:ERR|WARN|DEBUG|OK |FAIL |PASS |V8 READY|V8 UI|READY |ENGINE |CLOCK |FRAME |TEST |SUITE |INVALID )/.test(s))return;
  if(!/[一-龥]/.test(s)&&/^(?:ENG|GEN|FUEL|HUMAN|BUS|BAT|PILOT|OPT|AMMO|FEED|RAD|GUN|LIMB|ARMOR|FAN|HULL|BODY|BELT|TANK|MODULE|MOTOR|FLT|SOLID|SHIELD)$/.test(s))return;
  if(/^(?:Noto (?:Sans|Serif) CJK SC|Microsoft YaHei UI|STSong|LINL|LINR|BULK|PLUMB|SHELL|CONTROL|TRANSFER|MAG|COUPLING|RACK|POWER|GPU|SYS)$/.test(s.trim()))return;
  if(!keys.has(s))keys.set(s,{value:s,section:names[rel.replace(/^showcase\//,'').split('/')[0]]||'其它',refs:[]});
  let item=keys.get(s); let loc=rel+':'+line;
  if(item.refs.length<4&&!item.refs.includes(loc))item.refs.push(loc);
};
function walk(dir) {
 for(const e of fs.readdirSync(dir,{withFileTypes:true})){
  if(e.name[0]=='.'||['content','art','addons','tests'].includes(e.name))continue;
  const f=path.join(dir,e.name),rel=path.relative(root,f).split(path.sep).join('/');
  if(e.isDirectory()){walk(f);continue}
  if(!/\.(?:gd|tscn|tres)$/.test(f)||/(?:checks?|_test|_audit|_probe|smoke)\.gd$/.test(f))continue;
  let old=fs.readFileSync(f,'utf8');
  const lines=old.split('\n');
  for(let n=0;n<lines.length;n++){
   const line=lines[n];
   if(/^\s*(#|;|print\(|push_error\(|push_warning\(|assert\(|\[|@export_)/.test(line)&&!/^\s*\[.*[一-龥]/.test(line))continue;
   if(f.endsWith('.tscn')&&!/^\s*(?:text|tooltip_text|placeholder_text|title)\s*=/.test(line))continue;
   if(f.endsWith('.tres')&&(!line.includes('=')||!/[一-龥]/.test(line)))continue;
   // Ignore strings in comments. Recognise GDScript escapes without evaluating code.
   const re=/"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|#.*/g;
   for(const [s] of line.matchAll(re)){
    if(s.startsWith('#'))break;
    const raw=s.slice(1,-1);
    if(!/[一-龥]/.test(raw)&&!/(?:draw_string|text|_txt|label|title|display_name|heading|stamp\(|const ENG|caption|legend|prompt|short_name|tip|hint|_word|_say|_line|_print|banner|_ink|_stamp|_row|_cap|_status|_put|_name|_stat|tag|^ +["']|\.sync\(|\b(?:HEAT|AP|HE|SS\.11|T73|B8-B|T2|M1)\b)/.test(line))continue;
    let v=raw; if(s[0]==='"'){try{v=JSON.parse(s)}catch{}}else v=v.replace(/\\n/g,'\n').replace(/\\'/g,"'");
    entry(v,rel,n+1)
   }
  }
  if(!f.endsWith('.gd'))continue;
  let changes=[];
  for(const m of old.matchAll(/\b(draw_(?:multiline_)?string(?:_outline)?|get_(?:multiline_)?string_size)\s*\(/g)){
    const pos=m.index, args=[];let start=pos+m[0].length, level=0,quote="";
    if(/^\s*#/.test(old.slice(old.lastIndexOf('\n',pos)+1,pos)))continue;
    for(let j=start;j<old.length;j++){
      let c=old[j];
      if(quote){if(c==="\\")j++;else if(c===quote)quote="";continue;}
      if(c==="'"||c==='"'){quote=c;continue}
      if("([{".includes(c))level++;
      if((c===','||c===')')&&level===0){args.push([start,j]);if(c===')')break;start=j+1}
      if(")]}".includes(c))level--;
    }
    const arg=args[m[1].startsWith('get_')?0:2];if(!arg)throw Error(rel+' parser');
    const value=old.slice(...arg); if(value.includes(hook))continue;
    if(!value.trim()||/^[\s\d.]+$/.test(value))continue;
    changes.push(arg)
  }
  if(!changes.length)continue;
  if(process.argv.includes('--connect')){
    const edits=changes.flatMap(([a,b])=>[[a,hook],[b,')']]).sort((a,b)=>b[0]-a[0]);
    let next=old;for(let [at,s] of edits)next=next.slice(0,at)+s+next.slice(at);
    if(fs.readFileSync(f,'utf8')!==old)throw new Error(rel+' changed concurrently');
    fs.writeFileSync(f,next,'utf8');console.log('connected',rel,changes.length);
  }else untouched.push([rel,changes.length])
 }
}
walk(root);
const rows=[...keys.values()].sort((a,b)=>a.section.localeCompare(b.section,'zh-CN')||a.value.localeCompare(b.value,'zh-CN'));
const next=JSON.stringify(rows,null,1)+'\n';
if(!fs.existsSync(target)||fs.readFileSync(target,'utf8')!==next)fs.writeFileSync(target,next);
console.log('Text entries',rows.length,'unwired scripts',untouched.length);
if(untouched.length&&process.argv.includes('--check')){console.log(untouched);process.exitCode=1}
