// Private administrator configuration. Does not apply seals to PDFs or publish documents.
export const STAMP_LIMITS=Object.freeze({maxSourceBytes:10*1024*1024,maxDataChars:750000,maxDimension:1200});
export function inspectPngData(value){
  if(typeof value!=="string"||value.length>STAMP_LIMITS.maxDataChars||!/^data:image\/png;base64,[A-Za-z0-9+/]+={0,2}$/.test(value))throw Error("صورة الختم ليست PNG صالحة أو تجاوزت الحجم");
  let raw;try{raw=atob(value.slice(22));}catch{throw Error("بيانات صورة الختم غير صالحة");}
  const b=Uint8Array.from(raw,c=>c.charCodeAt(0)),v=new DataView(b.buffer);
  if(b.length<45||[137,80,78,71,13,10,26,10].some((n,i)=>b[i]!==n)||v.getUint32(8)!==13||String.fromCharCode(...b.slice(12,16))!=="IHDR"||String.fromCharCode(...b.slice(-8,-4))!=="IEND"||v.getUint32(b.length-12)!==0)throw Error("ملف PNG غير صالح");
  const width=v.getUint32(16),height=v.getUint32(20);
  if(width<1||height<1||width>STAMP_LIMITS.maxDimension||height>STAMP_LIMITS.maxDimension)throw Error("أبعاد صورة الختم غير مدعومة");
  return {width,height,byteLength:b.length};
}
export function fitGraphic(rect,width,height,pad=3){
  if(!Array.isArray(rect)||rect.length!==4||!rect.every(n=>Number.isFinite(n)&&n>=0)||rect[2]<=0||rect[3]<=0||!Number.isFinite(width)||!Number.isFinite(height)||width<=0||height<=0||!Number.isFinite(pad)||pad<0)throw Error("موضع الصورة غير صالح");
  const [x,y,w,h]=rect,p=Math.min(pad,w/4,h/4),scale=Math.min((w-2*p)/width,(h-2*p)/height);
  const dw=width*scale,dh=height*scale;
  return {x:x+(w-dw)/2,y:y+(h-dh)/2,width:dw,height:dh};
}
export async function prepareStampPng(file) {
  if(!file||file.size<1||file.size>STAMP_LIMITS.maxSourceBytes||!(/\.(png|jpe?g|webp)$/i.test(file.name)))throw Error("اختر صورة PNG أو JPEG أو WebP لا تتجاوز 10 ميجابايت");
  const bitmap=await createImageBitmap(file);
  try{
    if(!bitmap.width||!bitmap.height||bitmap.width*bitmap.height>25000000)throw Error("أبعاد الصورة الأصلية كبيرة؛ اختر صورة أصغر");
    for(const max of [1200,1000,800,600,400]){
      const scale=Math.min(1,max/Math.max(bitmap.width,bitmap.height)),canvas=document.createElement("canvas");
      canvas.width=Math.max(1,Math.round(bitmap.width*scale));canvas.height=Math.max(1,Math.round(bitmap.height*scale));
      const ctx=canvas.getContext("2d");ctx.drawImage(bitmap,0,0,canvas.width,canvas.height);
      const data=canvas.toDataURL("image/png");
      if(data.length<=STAMP_LIMITS.maxDataChars){inspectPngData(data);return data;}
    }
    throw Error("تعذر تجهيز الصورة ضمن الحد المسموح");
  }finally{bitmap.close();}
}
export function mountStampSettings(root,{loadStatus,saveStamp,disableStamp}){
  const el=(t,label)=>{const x=document.createElement(t);if(label!==undefined)x.textContent=label;return x;};
  const status=el("p","جارٍ التحقق من إعداد الختم…");status.setAttribute("role","status");
  const file=el("input");file.type="file";file.accept=".png,.jpg,.jpeg,.webp,image/png,image/jpeg,image/webp";file.setAttribute("aria-label","اختيار صورة ختم المدرسة");
  const preview=el("img");preview.alt="معاينة الصورة المختارة محليًا";preview.style.cssText="max-width:220px;max-height:130px;object-fit:contain;background:white;border:1px solid #d8e3e0;padding:6px";preview.hidden=true;
  const auth=el("input");auth.type="checkbox";const authLabel=el("label");authLabel.append(auth,el("span","أقر بأنني مخوّل من المدرسة بإعداد صورة الختم للاستخدام في التكاليف."));
  const save=el("button","حفظ صورة الختم لهذه المدرسة");save.type="button";save.disabled=true;
  const disable=el("button","إيقاف استخدام الختم");disable.type="button";disable.disabled=true;
  const msg=el("p");msg.setAttribute("role","status");
  root.append(el("p","يُحفظ الختم في سجل خاص بالمدرسة، ولا يؤدي حفظه إلى ختم أو إرسال أي مستند أو تغيير الوثائق السابقة."),status,file,preview,authLabel,save,disable,msg);
  let seq=0,data=null,active=false,busy=false;
  function controls(){save.disabled=busy||!data||!auth.checked;disable.disabled=busy||!active;file.disabled=busy;auth.disabled=busy;}
  async function refresh(){try{const row=await loadStatus();if(!root.isConnected)return;active=!!row?.active;status.textContent=active?"صورة ختم معتمدة ومحفوظة لهذه المدرسة.":"لا يوجد ختم نشط لهذه المدرسة.";if(active&&row.updated_at)status.textContent+=" آخر تحديث: "+new Date(row.updated_at).toLocaleString("ar-SA",{timeZone:"Asia/Riyadh"});}catch{active=false;status.textContent="تعذر قراءة إعداد الختم. لم يتغير أي سجل.";}controls();}
  file.onchange=async()=>{const n=++seq;data=null;preview.hidden=true;preview.removeAttribute("src");auth.checked=false;msg.textContent="";controls();if(!file.files?.[0])return;try{const p=await prepareStampPng(file.files[0]);if(n!==seq||!root.isConnected)return;data=p;preview.src=p;preview.hidden=false;msg.textContent="تم تجهيز المعاينة محليًا؛ لم تحفظ الصورة بعد.";}catch(e){if(n===seq)msg.textContent=e.message||"تعذر تجهيز الصورة";}controls();};
  auth.onchange=controls;
  save.onclick=async()=>{if(!data||!auth.checked||busy)return;if(!confirm("حفظ هذه الصورة كإصدار جديد لختم المدرسة؟ لن تتغير المستندات السابقة."))return;busy=true;controls();try{await saveStamp(data,true);data=null;file.value="";preview.hidden=true;preview.removeAttribute("src");auth.checked=false;msg.textContent="تم حفظ الإصدار الجديد. لم تُطبق الصورة على أي مستند.";await refresh();}catch(e){msg.textContent="تعذر حفظ الصورة: "+(e.message||"خطأ");}finally{busy=false;controls();}};
  disable.onclick=async()=>{if(!active||busy||!confirm("إيقاف الختم للاستخدام المستقبلي فقط مع حفظ الإصدارات السابقة؟"))return;busy=true;controls();try{await disableStamp();msg.textContent="تم إيقاف الاستخدام المستقبلي. بقي سجل الإصدارات محفوظًا.";await refresh();}catch(e){msg.textContent="تعذر الإيقاف: "+(e.message||"خطأ");}finally{busy=false;controls();}};
  void refresh();
}
