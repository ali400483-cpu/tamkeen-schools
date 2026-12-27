(function(root){
'use strict';
const endpoint='https://qorcescvkfhwgqgphzcj.supabase.co/functions/v1/tamkeen-live-library-completion';
const kinds=[['book','الكتب'],['curriculum','توزيع المنهج'],['specification','جدول المواصفات']];
const stageNames={primary:'الابتدائية',middle:'المتوسطة',secondary:'الثانوية'};
function kindState(row,key){
  if(!row.is_lesson)return 'not_applicable';
  if(Number(row[key+'_verified'])>0)return 'matched';
  if(Number(row[key+'_catalog'])>0)return 'unverified';
  return 'missing';
}
function summarize(rows){
  const lessons=rows.filter(r=>r.is_lesson),counts={};
  for(const [k] of kinds) counts[k]={matched:lessons.filter(r=>kindState(r,k)==='matched').length,unverified:lessons.filter(r=>kindState(r,k)==='unverified').length,missing:lessons.filter(r=>kindState(r,k)==='missing').length};
  return {total:rows.length,lessons:lessons.length,nonLesson:rows.length-lessons.length,counts};
}
function selectRows(rows,filters){
 return rows.filter(r=>(!filters.term||r.academic_year+'|'+r.semester===filters.term)
 &&(!filters.department||r.department_code===filters.department)
 &&(!filters.stage||r.stage===filters.stage)
 &&(!filters.grade||r.stage+'|'+r.grade_number===filters.grade)
 &&(!filters.search||String(r.subject_name).toLowerCase().includes(filters.search.toLowerCase()))
 &&(!filters.missing||kindState(r,filters.missing)==='missing'));
}
function el(tag,text,cls){const n=document.createElement(tag);if(text!=null)n.textContent=text;if(cls)n.className=cls;return n;}
function field(label,control){const div=el('div',null,'tl-library-field'),l=el('label',label);l.append(control);div.append(l);return div;}
function options(select,map,all){const old=select.value;select.replaceChildren();if(all!=null){const o=el('option',all);o.value='';select.append(o)}for(const [key,label] of map){const o=el('option',label);o.value=key;select.append(o)}if([...select.options].some(o=>o.value===old))select.value=old;}
function table(parent,headers,rows){const wrap=el('div',null,'tl-library-table-wrap'),t=el('table'),thead=el('thead'),tr=el('tr'),tb=el('tbody');for(const label of headers){const th=el('th',label);th.scope='col';tr.append(th)}thead.append(tr);for(const cells of rows){const row=el('tr');for(const value of cells)row.append(value instanceof Node?value:el('td',String(value)));tb.append(row)}t.append(thead,tb);wrap.append(t);parent.append(wrap);}
function labelState(row,key){
 const state=kindState(row,key),labels={matched:'مطابق في الفهرس',unverified:'مطابق غير متحقق التخزين',missing:'لا توجد مطابقة',not_applicable:'لا ينطبق'};
 return el('td',labels[state],'tl-library-'+state);
}
async function mount(host,db,schoolId,school){
 const panel=el('section',null,'tl-library-report');panel.dir='rtl';
 const h=el('h2','تقرير اكتمال المكتبة'),scope=el('p',school.name||'المدرسة','tl-library-scope');
 const note=el('p','المصدر: أحدث جدول منشور لكل فصل دراسي. المطابقة في الفهرس لا تعني أن الملف معتمد أو متاح للمدرسة؛ لا تُنقل الملفات ولا تُمنح صلاحيات وصول من هذا التقرير.','tl-library-note');
 const controls=el('div',null,'tl-library-controls'),status=el('p','جارٍ التحقق من البيانات…','tl-library-status'),result=el('div');
 status.setAttribute('role','status');status.setAttribute('aria-live','polite');
 const term=el('select'),dept=el('select'),stage=el('select'),grade=el('select'),search=el('input'),missing=el('select');
 search.type='search';search.placeholder='اسم المادة';
 const refresh=el('button','تحديث'),print=el('button','طباعة التقرير');refresh.type=print.type='button';print.disabled=true;
 const actions=el('div',null,'tl-library-actions');actions.append(refresh,print);
 controls.append(field('العام والفصل الدراسي',term),field('القسم',dept),field('المرحلة',stage),field('الصف',grade),field('المادة',search),field('الناقص في الفهرس',missing));
 options(missing,kinds,'جميع الحالات');
 panel.append(h,scope,note,controls,actions,status,result);host.append(panel);
 let all=[],serial=0,loaded=false,generated='';
 function filters(){return {term:term.value,department:dept.value,stage:stage.value,grade:grade.value,search:search.value.trim(),missing:missing.value};}
 function resetDimensions(){
  const termRows=all.filter(r=>!term.value||r.academic_year+'|'+r.semester===term.value);
  options(dept,new Map(termRows.map(r=>[r.department_code,r.department_name])),'كل الأقسام');
  const deptRows=termRows.filter(r=>!dept.value||r.department_code===dept.value);
  options(stage,new Map(deptRows.map(r=>[r.stage,stageNames[r.stage]||r.stage])),'كل المراحل');
  const stageRows=deptRows.filter(r=>!stage.value||r.stage===stage.value);
  options(grade,new Map(stageRows.map(r=>[r.stage+'|'+r.grade_number,r.grade_name])),'كل الصفوف');
 }
 function draw(){
  if(!loaded)return;
  const rows=selectRows(all,filters()),sum=summarize(rows);
  result.replaceChildren();
  const metrics=el('div',null,'tl-library-metrics');
  for(const [label,value] of [['حالات صف/مادة في الجدول',sum.total],['مواد تعليمية في النطاق',sum.lessons],['كتب مطابقة',sum.counts.book.matched],['توزيعات مطابقة',sum.counts.curriculum.matched],['مواصفات مطابقة',sum.counts.specification.matched]]){
    const card=el('div',null,'tl-library-metric');card.append(el('small',label),el('strong',String(value)));metrics.append(card);
  }
  result.append(metrics);
  const context=el('p',term.options[term.selectedIndex]?.textContent||'جميع الفصول','tl-library-scope');result.append(context);
  if(!rows.length){result.append(el('p','لا توجد حالات في النطاق المحدد.'));print.disabled=true;return;}
  print.disabled=false;
  const g=new Map();for(const r of rows){const k=[r.academic_year,r.semester,r.department_code,r.stage,r.grade_number].join('|');if(!g.has(k))g.set(k,[]);g.get(k).push(r);}
  result.append(el('h3','الملخص حسب الصف والقسم'));
  table(result,['القسم','الصف','مواد الجدول','كتب مطابقة / بلا مطابقة','توزيعات مطابقة / بلا مطابقة','مواصفات مطابقة / بلا مطابقة'],[...g.values()].map(rs=>{
    const s=summarize(rs);return [rs[0].department_name,rs[0].grade_name,s.total,...kinds.map(([k])=>s.counts[k].matched+' / '+s.counts[k].missing+(s.counts[k].unverified?' ('+s.counts[k].unverified+' غير متحقق)':''))];
  }));
  result.append(el('h3','التفاصيل حسب المادة'));
  table(result,['القسم','المرحلة','الصف','المادة','الكتاب','التوزيع','المواصفات'],rows.map(r=>[r.department_name,stageNames[r.stage]||r.stage,r.grade_name,r.subject_name,...kinds.map(([k])=>labelState(r,k))]));
  result.append(el('p','الأنشطة غير المصنفة حصة تعليمية موجودة في عدد الجدول، ولا تُحسب ضمن نقص الموارد. عدم المطابقة يعني غياب مورد مطابق في الفهرس المركزي، وليس حكمًا على جميع ملفات المدرسة.','tl-library-note'));
  if(generated){const dt=new Date(generated);if(Number.isFinite(+dt))result.append(el('small','وقت التحقق: '+dt.toLocaleString('ar-SA',{timeZone:'Asia/Riyadh',calendar:'gregory'})));}
 }
 async function load(){
  const n=++serial;loaded=false;print.disabled=true;refresh.disabled=true;result.replaceChildren();status.textContent='جارٍ تحميل أحدث تقرير من تمكين LIVE…';
  try{
   const session=await db.auth.getSession(),token=session.data?.session?.access_token;if(session.error||!token)throw Error('AUTH_REQUIRED');
   const res=await fetch(endpoint,{method:'POST',headers:{Authorization:'Bearer '+token,'Content-Type':'application/json'},body:JSON.stringify({action:'list',source_school_id:schoolId}),cache:'no-store'});
   const json=await res.json().catch(()=>({}));if(!res.ok||!json.ok||json.source_school_id!==schoolId||!Array.isArray(json.data?.rows))throw Error(json.error||'REPORT_FAILED');
   if(n!==serial||!panel.isConnected)return;
   all=json.data.rows;generated=json.data.generated_at;const terms=new Map(all.map(r=>[r.academic_year+'|'+r.semester,r.academic_year+'هـ — الفصل '+({1:'الأول',2:'الثاني',3:'الثالث'}[r.semester]||r.semester)]));
   options(term,terms,null);resetDimensions();loaded=true;status.textContent=all.length?'تمت قراءة المطابقة من الجدول المنشور؛ لا توجد إتاحة جديدة من التقرير.':'لا يوجد جدول منشور لهذه المدرسة حتى الآن.';draw();
  }catch(e){if(n===serial&&panel.isConnected){status.textContent=({AUTH_REQUIRED:'سجل الدخول مجددًا بحساب الإدارة.',AUTH_FAILED:'انتهت صلاحية الجلسة.',SCHOOL_DENIED:'التقرير متاح لإدارة المدرسة المخولة فقط.'})[e.message]||'تعذر تحميل التقرير؛ أعد المحاولة.';}}
  finally{if(n===serial&&panel.isConnected)refresh.disabled=false;}
 }
 term.onchange=dept.onchange=stage.onchange=()=>{resetDimensions();draw()};grade.onchange=missing.onchange=draw;search.oninput=draw;refresh.onclick=load;
 print.onclick=()=>{document.body.classList.add('tl-library-print');const clear=()=>document.body.classList.remove('tl-library-print');window.addEventListener('afterprint',clear,{once:true});try{window.print()}finally{clear()}};
 if(!document.getElementById('tl-library-completion-css')){
  const css=el('style');css.id='tl-library-completion-css';css.textContent='.tl-library-report{padding:14px;max-width:100%;background:#fff;border:1px solid #d5e2df;border-radius:12px;color:#244a54}.tl-library-controls,.tl-library-metrics{display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:10px;margin:12px 0}.tl-library-field label{display:block;font-weight:600}.tl-library-field input,.tl-library-field select{display:block;width:100%;margin-top:5px;box-sizing:border-box;min-height:40px}.tl-library-actions{display:flex;gap:8px;flex-wrap:wrap}.tl-library-note{padding:10px 12px;background:#fff8e6;border:1px solid #e7d59f;border-radius:8px;color:#554016}.tl-library-metric{background:#f1f7f5;border:1px solid #d9e7e0;padding:13px;border-radius:10px}.tl-library-metric strong{display:block;font-size:1.6rem;color:#135c4a}.tl-library-table-wrap{overflow:auto;margin:10px 0}.tl-library-report table{border-collapse:collapse;width:100%;min-width:680px}.tl-library-report th,.tl-library-report td{padding:9px;border:1px solid #d6e2df;text-align:right;vertical-align:middle}.tl-library-report th{background:#eaf3f0}.tl-library-matched{background:#e9f5ec;color:#205b39}.tl-library-missing{background:#fff4e4;color:#67450d}.tl-library-unverified{background:#fff8d8;color:#624c0c}.tl-library-not_applicable{color:#56615d;background:#f1f3f2}.tl-library-status{min-height:1.5em}@media print{body.tl-library-print *{visibility:hidden!important}body.tl-library-print .tl-library-report,body.tl-library-print .tl-library-report *{visibility:visible!important}body.tl-library-print .tl-library-report{position:absolute;top:0;right:0;width:100%;border:0;padding:0;color:#000}body.tl-library-print .tl-library-controls,body.tl-library-print .tl-library-actions{display:none!important}body.tl-library-print .tl-library-table-wrap{overflow:visible}body.tl-library-print .tl-library-report table{min-width:0;font-size:10pt}body.tl-library-print tr{break-inside:avoid}}';
  document.head.append(css);
 }
 await load();
}
const api={mount,summarize,selectRows,kindState};if(typeof module!=='undefined'&&module.exports)module.exports=api;else root.TamkeenLibraryCompletion=api;
})(typeof window==='undefined'?globalThis:window);
