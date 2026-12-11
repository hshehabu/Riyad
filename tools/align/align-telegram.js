const fs=require('fs');const [,,exp,durs,out]=process.argv;
const d=JSON.parse(fs.readFileSync(exp,'utf8'));
const txt=m=>typeof m.text==='string'?m.text:(m.text||[]).map(t=>typeof t==='string'?t:t.text).join('');
const AR='٠١٢٣٤٥٦٧٨٩';const lat=s=>s.replace(/[٠-٩]/g,c=>AR.indexOf(c));
const audio=[];
for(const m of d.messages){
  if(m.media_type!=='audio_file'||!m.duration_seconds) continue;
  const t=lat(txt(m)), title=lat((m.title||'')+' '+(m.file_name||''));
  if(!/ሪያዱ|ሪያድ|رياض/.test(t+title)) continue;
  const part=(t.match(/ክፍል\s*[:：-]*\s*(\d+)/)||t.match(/الصالحين[^\n]*?-\s*0*(\d+)/)||[])[1];
  const h=t.match(/(?:ሐዲስ|ሐዲሥ|ሀዲስ)\s*ቁጥር\s*[:：-]*\s*(\d+)(?:\s*[-–—_]\s*(\d+))?/)||t.match(/رقم\s*الحديث\s*[:：-]*\s*(\d+)(?:\s*[-–—_]\s*(\d+))?/);
  let h1=h?+h[1]:null,h2=h&&h[2]?+h[2]:null;
  if(h1&&h2&&h2<h1&&String(h2).length<String(h1).length){ /* e.g. 579-5 typo */ h2=null; }
  // RTL captions sometimes write the range reversed (١١-٨)
  if(h1&&h2&&h2<h1) [h1,h2]=[h2,h1];
  audio.push({id:m.id,date:m.date.slice(0,10),dur:m.duration_seconds,part:part?+part:null,h1,h2,title:m.title||''});
}
const local=fs.readFileSync(durs,'utf8').trim().split('\n').map(l=>{const [n,s]=l.split(' ');return{lesson:+n,dur:+s};});
// match each local file to a telegram audio post with duration within 1s; prefer same caption part
const res=[];let unmatched=[],ambiguous=[];
for(const L of local){
  const c=audio.filter(a=>Math.abs(a.dur-L.dur)<=1.5);
  let pick=c.find(a=>a.part===L.lesson)||(c.length===1?c[0]:null);
  if(!c.length) unmatched.push(L.lesson); else if(!pick){ambiguous.push(L.lesson);pick=c.sort((a,b)=>Math.abs(a.part-L.lesson)-Math.abs(b.part-L.lesson))[0];}
  res.push({lesson:L.lesson,dur:Math.round(L.dur),tg:pick?pick.id:null,tgPart:pick?pick.part:null,h1:pick?pick.h1:null,h2:pick?pick.h2:null,date:pick?pick.date:null});
}
console.log('telegram riyad audio posts:',audio.length);
console.log('matched by duration:',res.filter(r=>r.tg).length,'/',local.length,' unmatched:',unmatched.join(',')||'none',' ambiguous:',ambiguous.join(',')||'none');
const off=res.filter(r=>r.tg&&r.tgPart!==r.lesson);console.log('caption lesson no != file no:',off.length,off.slice(0,20).map(r=>`${r.lesson}->${r.tgPart}`).join(' '));
console.log('with hadith start:',res.filter(r=>r.h1).length,' without:',res.filter(r=>!r.h1).map(r=>r.lesson).join(','));
let p=null;for(const r of res){if(r.h1&&p&&p.h2&&(r.h1-p.h2>1||r.h1-p.h2<0))console.log(' jump',`L${p.lesson}(${p.h1}-${p.h2}) -> L${r.lesson}(${r.h1}-${r.h2})`);if(r.h1)p=r;}
const extra=audio.filter(a=>!res.some(r=>r.tg===a.id));console.log('telegram lessons not in local files:',extra.map(a=>`${a.part}(${a.h1}-${a.h2},${a.date})`).join(' '));
fs.writeFileSync(out,JSON.stringify(res,null,1));
