// Read-only batch preparation. Never uploads, stamps, or publishes documents.
export const LIMITS = Object.freeze({ maxFiles: 250, maxPdfBytes: 10 * 1024 * 1024, maxBatchBytes: 200 * 1024 * 1024, maxZipBytes: 200 * 1024 * 1024 });
const clean = value => String(value ?? "").normalize("NFKC").replace(/[\u200e\u200f\u202a-\u202e\u2066-\u2069]/g,"").trim();
export function normalizeEmployeeNumber(value) {
  const v = clean(value).replace(/[٠-٩]/g,c=>String(c.charCodeAt(0)-0x660)).replace(/[۰-۹]/g,c=>String(c.charCodeAt(0)-0x6f0)).replace(/\s+/g,"");
  return /^[0-9]{2,20}$/.test(v) ? v : "";
}
export function normalizeName(value) {
  return clean(value).replace(/[\u0640\u064b-\u065f\u0670]/g,"").replace(/\s+/g," ").trim().toLowerCase();
}
function unique(values){return [...new Set(values.filter(Boolean))]}
export function extractIdentity(lines) {
  const numbers=[], names=[];
  for(const line of lines.map(clean)) {
    // Only explicitly labeled work numbers; do not extract national ID numbers.
    for(const m of line.matchAll(/(?:الرقم\s*الوظيفي|employee\s*(?:number|no\.?|id))\s*[:：]?\s*([٠-٩۰-۹0-9]{2,20})(?![٠-٩۰-۹0-9])/gi)) numbers.push(normalizeEmployeeNumber(m[1]));
    for(const m of line.matchAll(/(?:^|\s)(?:اسم\s*(?:المعلم(?:ة)?|الموظف(?:ة)?|المستلم)|الاسم|employee\s*name)\s*[:：]\s*(.+?)(?=\s+(?:الرقم\s*الوظيفي|الهوية|الإقامة|المسمى|المدرسة|التاريخ|employee\s*(?:number|id))\s*[:：]|$)/gi)) {
      const candidate=normalizeName(m[1]);
      if(candidate.length>=4 && candidate.split(" ").length>=2 && /^[\p{L}\p{M}\s]+$/u.test(candidate)) names.push(candidate);
    }
  }
  const n=unique(numbers), s=unique(names);
  return { employeeNumber:n.length===1?n[0]:"", name:s.length===1?s[0]:"", conflict:n.length>1||s.length>1 };
}
export function planMatches(documents, roster) {
  const entries=roster.filter(r=>r?.member_id && r?.full_name && r?.is_active!==false);
  const byNumber=new Map(), byName=new Map();
  for(const r of entries) {
    const put=(m,k)=>{if(k)m.set(k,[...(m.get(k)||[]),r])};
    put(byNumber,normalizeEmployeeNumber(r.employee_number));
    put(byName,normalizeName(r.full_name));
  }
  const results=documents.map(doc=>{
    const identity=doc.identity||{}, number=normalizeEmployeeNumber(identity.employeeNumber), name=normalizeName(identity.name);
    const base={docId:doc.docId,fileName:doc.fileName,identity:{employeeNumber:number,name},status:"review",candidate:null,reason:""};
    if(doc.error||identity.conflict)return {...base,status:"blocked",reason:doc.error||"تعارض في بيانات الهوية داخل الملف"};
    const num=number?byNumber.get(number)||[]:[], named=name?byName.get(name)||[]:[];
    if(number&&num.length!==1)return {...base,status:"blocked",reason:"الرقم الوظيفي غير مطابق أو مكرر"};
    if(num.length===1){
      const r=num[0];
      if(name&&normalizeName(r.full_name)!==name)return {...base,status:"blocked",reason:"الاسم والرقم الوظيفي لا يتطابقان"};
      return {...base,status:name?"exact":"review",candidate:r.member_id,reason:name?"مطابقة الاسم والرقم؛ تحتاج اعتماد الإدارة":"رقم مطابق؛ الاسم غير مستخرج، يحتاج مراجعة"};
    }
    if(named.length===1)return {...base,status:"review",candidate:named[0].member_id,reason:"اسم مطابق فقط؛ يحتاج تحققًا يدويًا"};
    return {...base,status:"blocked",reason:named.length>1?"اسم مكرر":"تعذر العثور على مستلم مطابق"};
  });
  const recipients=new Map(), hashes=new Map();
  for(let i=0;i<results.length;i++){
    const candidate=results[i].candidate,hash=documents[i].sha256;
    if(candidate)recipients.set(candidate,[...(recipients.get(candidate)||[]),i]);
    if(hash)hashes.set(hash,[...(hashes.get(hash)||[]),i]);
  }
  for(const map of [recipients,hashes])for(const group of map.values())if(group.length>1)for(const i of group)results[i]={...results[i],status:"blocked",reason:"استمارة أو مستلم مكرر في الدفعة؛ يلزم المراجعة"};
  return results;
}
function bad(message){throw new Error(message);}
function crc32(bytes){let crc=-1;for(const b of bytes){crc^=b;for(let i=0;i<8;i++)crc=(crc>>>1)^((crc&1)?0xedb88320:0);}return (crc^-1)>>>0;}
function safeFileName(name){const normalized=name.replace(/\\/g,"/");if(normalized.startsWith("/")||/^[a-z]:/i.test(normalized)||normalized.split("/").some(x=>x===".."||x==="."))bad("مسار غير آمن داخل الملف المضغوط");return normalized.split("/").pop();}
async function inflateBounded(bytes, expected) {
  if(typeof DecompressionStream!=="function")bad("المتصفح لا يدعم فك ضغط ZIP، اختر ملفات PDF مباشرة");
  const reader=new Blob([bytes]).stream().pipeThrough(new DecompressionStream("deflate-raw")).getReader();
  const output=new Uint8Array(expected);let at=0;
  try{while(true){const {done,value}=await reader.read();if(done)break;if(at+value.length>expected)bad("الملف المضغوط يتجاوز الحجم المعلن");output.set(value,at);at+=value.length;}}finally{await reader.cancel().catch(()=>{});}
  if(at!==expected)bad("حجم ملف PDF غير مطابق للفهرس المضغوط");
  return output;
}
export async function readZipPdfs(file, limits=LIMITS){
  if(file.size>limits.maxZipBytes)bad("حجم ZIP يتجاوز الحد الفني؛ قسّم الدفعة");
  const bytes=new Uint8Array(await file.arrayBuffer()),v=new DataView(bytes.buffer),len=bytes.length;
  if(len<22)bad("ZIP غير صالح");
  const u16=o=>v.getUint16(o,true),u32=o=>v.getUint32(o,true);
  let end=-1;for(let i=len-22;i>=Math.max(0,len-65557);i--)if(u32(i)===0x06054b50&&i+22+u16(i+20)===len){end=i;break;}
  if(end<0||u16(end+4)!==0||u16(end+6)!==0||u16(end+8)!==u16(end+10))bad("ZIP غير صالح أو متعدد الأجزاء");
  const count=u16(end+10), centralSize=u32(end+12),central=u32(end+16);
  if(count===65535||centralSize===0xffffffff||central===0xffffffff||central+centralSize!==end||count>limits.maxFiles*3)bad("صيغة ZIP أو عدد المدخلات غير مدعوم");
  let pos=central,total=0;const files=[],seen=new Set();
  for(let i=0;i<count;i++){
    if(pos+46>end||u32(pos)!==0x02014b50)bad("فهرس ZIP تالف");
    const flags=u16(pos+8),method=u16(pos+10),crc=u32(pos+16),compressed=u32(pos+20),size=u32(pos+24),nameLen=u16(pos+28),extra=u16(pos+30),comment=u16(pos+32),disk=u16(pos+34),local=u32(pos+42),next=pos+46+nameLen+extra+comment;
    if(next>end||disk!==0||[size,compressed,local].includes(0xffffffff))bad("مدخل ZIP غير صالح أو غير مدعوم");
    const rawName=new TextDecoder("utf-8",{fatal:false}).decode(bytes.subarray(pos+46,pos+46+nameLen));pos=next;
    const name=safeFileName(rawName);
    if(!name||rawName.startsWith("__MACOSX/")||!name.toLowerCase().endsWith(".pdf"))continue;
    if(seen.has(name))bad("أسماء PDF مكررة داخل ZIP");seen.add(name);
    if(flags&1||![0,8].includes(method)||size<5||size>limits.maxPdfBytes||files.length>=limits.maxFiles||total+size>limits.maxBatchBytes)bad("PDF مشفر أو حجم/عدد الملفات يتجاوز الحدود");
    if(local+30>central||u32(local)!==0x04034b50||u16(local+8)!==method||(u16(local+6)&1))bad("بيانات ZIP غير متطابقة");
    const start=local+30+u16(local+26)+u16(local+28);
    if(start>central||compressed>central-start)bad("موضع ملف ZIP غير صالح");
    const raw=bytes.subarray(start,start+compressed);
    const output=method===0?raw:await inflateBounded(raw,size);
    if(output.length!==size||crc32(output)!==crc||new TextDecoder().decode(output.subarray(0,5))!=="%PDF-")bad("ملف PDF تالف داخل ZIP");
    total+=size;files.push(new File([output],name,{type:"application/pdf"}));
  }
  if(pos!==end||!files.length)bad("لا توجد ملفات PDF صالحة في ZIP");
  return files;
}
export async function collectPdfFiles(inputs,limits=LIMITS) {
  const result=[];let total=0;
  for(const f of inputs){
    const list=f.name.toLowerCase().endsWith(".zip")?await readZipPdfs(f,limits):[f];
    for(const pdf of list){
      if(!pdf.name.toLowerCase().endsWith(".pdf")||pdf.size<5||pdf.size>limits.maxPdfBytes||await pdf.slice(0,5).text()!=="%PDF-")bad("اختر ملف PDF صالحًا أو ZIP يحتوي على PDF");
      if(result.length>=limits.maxFiles||total+pdf.size>limits.maxBatchBytes)bad("الدفعة تتجاوز الحدود الفنية؛ قسّم الملفات");
      total+=pdf.size;result.push(pdf);
    }
  }
  if(!result.length)bad("اختر ملفًا واحدًا على الأقل");
  return result;
}
export async function inspectPdfIdentity(file,pdfjs) {
  const pdf=await pdfjs.getDocument({data:new Uint8Array(await file.arrayBuffer()),isEvalSupported:false}).promise;
  try{
    if(pdf.numPages<1||pdf.numPages>100)bad("عدد صفحات PDF غير مدعوم");
    const lines=[];
    for(let i=1;i<=Math.min(3,pdf.numPages);i++){
      const page=await pdf.getPage(i), text=await page.getTextContent(), rows=new Map();
      for(const item of text.items){if(!item.str)continue;const y=Math.round((item.transform?.[5]||0)/3)*3;rows.set(y,[...(rows.get(y)||[]),item]);}
      for(const items of rows.values()){lines.push(items.map(x=>x.str).join(" "));lines.push([...items].sort((a,b)=>(b.transform?.[4]||0)-(a.transform?.[4]||0)).map(x=>x.str).join(" "));}
    }
    const digest=await crypto.subtle.digest("SHA-256",await file.arrayBuffer());
    return {identity:extractIdentity(lines),sha256:[...new Uint8Array(digest)].map(x=>x.toString(16).padStart(2,"0")).join("")};
  }finally{await pdf.destroy();}
}

export function validateTemplatePage(template, page) {
  return !!template&&!!page&&Number.isInteger(template.page)&&template.page>=1&&page.page===template.page&&
    Math.abs(page.width-template.width)<=1&&Math.abs(page.height-template.height)<=1&&page.rotation===template.rotation;
}

export function mountBatchPreview(root,{loadRoster,loadPdfjs}){
  const el=(t,label)=>{const n=document.createElement(t);if(label!==undefined)n.textContent=label;return n;};
  const status=el('p','اختر ملف PDF واحدًا أو عدة ملفات أو ZIP، ثم شغّل المطابقة. لا يتم إرسال أو ختم أي ملف من هذه المعاينة.');
  status.setAttribute('role','status');
  const input=el('input');input.type='file';input.accept='.pdf,.zip,application/pdf,application/zip';input.multiple=true;input.setAttribute('aria-label','ملفات التكاليف');
  const run=el('button','معاينة المطابقة');run.type='button';const clear=el('button','مسح المعاينة');clear.type='button';
  const info=el('p'),results=el('div');root.append(status,input,run,clear,info,results);
  let serial=0;
  clear.onclick=()=>{serial++;input.value='';results.replaceChildren();info.textContent='';status.textContent='تم مسح المعاينة.';run.disabled=false;};
  input.onchange=()=>{serial++;results.replaceChildren();info.textContent='';status.textContent='جاهز للمعاينة.';run.disabled=false;};
  run.onclick=async()=>{
    const current=++serial;run.disabled=true;results.replaceChildren();info.textContent='';status.textContent='جارٍ فحص الملفات في المتصفح…';
    try{
      const roster=await loadRoster(),files=await collectPdfFiles([...input.files]),lib=await loadPdfjs(),docs=[];
      if(current!==serial||!root.isConnected)return;
      for(let i=0;i<files.length;i++){
        if(current!==serial||!root.isConnected)return;
        const file=files[i];status.textContent='فحص '+(i+1)+' من '+files.length;
        try{docs.push({docId:String(i),fileName:file.name,...await inspectPdfIdentity(file,lib)});}
        catch{docs.push({docId:String(i),fileName:file.name,error:'تعذر قراءة الملف؛ يحتاج مراجعة'});}
      }
      if(current!==serial||!root.isConnected)return;
      const plans=planMatches(docs,roster),names=new Map(roster.map(r=>[r.member_id,r.full_name]));
      info.textContent='الملفات: '+plans.length+' | مطابقات الاسم والرقم: '+plans.filter(p=>p.status==='exact').length+' | تحتاج مراجعة: '+plans.filter(p=>p.status!=='exact').length;
      const table=el('table');table.style.width='100%';const header=el('tr');for(const name of ['الملف','الحساب المقترح','نتيجة المطابقة'])header.append(el('th',name));const head=el('thead');head.append(header);table.append(head);const body=el('tbody');
      for(const p of plans){const tr=el('tr');tr.append(el('td',p.fileName),el('td',p.candidate?names.get(p.candidate)||'—':'—'),el('td',p.reason));body.append(tr);}table.append(body);results.append(table);
      status.textContent='اكتملت المعاينة فقط. لم تُرسل الوثائق ولم يطبق أي ختم؛ اعتماد المطابقة والإرسال الجماعي مرحلة لاحقة.';
    }catch(e){if(current===serial&&root.isConnected)status.textContent='تعذرت المعاينة: '+(e.message||'خطأ');}
    finally{if(current===serial)run.disabled=false;}
  };
}
