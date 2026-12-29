Deno.serve(async(req)=>{
 const allowedOrigins = new Set(["https://ali400483-cpu.github.io", "https://tamkeen-schools.com"]);
 const origin = req.headers.get("Origin") || "https://ali400483-cpu.github.io";
 const headers={"Access-Control-Allow-Origin":allowedOrigins.has(origin)?origin:"https://ali400483-cpu.github.io","Access-Control-Allow-Headers":"authorization, apikey, content-type, x-client-info","Access-Control-Allow-Methods":"POST, OPTIONS","Cache-Control":"no-store","Vary":"Origin"};
 const reply=(data,status=200)=>Response.json(data,{status,headers});
 if(!allowedOrigins.has(origin))return reply({error:"ORIGIN_DENIED"},403);
 if(req.method==="OPTIONS")return new Response(null,{status:204,headers});
 if(req.method!=="POST")return reply({error:"METHOD_DENIED"},405);
 const token=req.headers.get("Authorization");
 if(!token||!/^Bearer \S+$/i.test(token))return reply({error:"AUTH_REQUIRED"},401);
 const sourceUrl=Deno.env.get("TAMKEEN_SOURCE_URL"),sourceKey=Deno.env.get("TAMKEEN_SOURCE_ANON_KEY"),liveUrl=Deno.env.get("SUPABASE_URL"),liveKey=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
 if(!sourceUrl||!sourceKey||!liveUrl||!liveKey)return reply({error:"NOT_CONFIGURED"},503);
 const platformId="00000000-0000-4000-8000-000000000001";
 const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
 const validId=x=>typeof x==="string"&&uuid.test(x);
 const date=x=>typeof x==="string"&&/^\d{4}-\d{2}-\d{2}$/.test(x);
 const clock=x=>typeof x==="string"&&/^([01]\d|2[0-3]):[0-5]\d$/.test(x);
 const shortText=x=>x==null||typeof x==="string"&&x.length<=500;
 try{
  let b;try{const raw=await req.text();if(raw.length>12000)return reply({error:"INVALID_REQUEST"},400);b=JSON.parse(raw);}catch{return reply({error:"INVALID_REQUEST"},400);}
  if(!b||typeof b!=="object"||Array.isArray(b)||!validId(b.source_school_id)||!["day","create","direct_cover","cover_plan","review","assign","ack","read","supervision_day","supervision_options","supervision_assign","supervision_transition"].includes(b.action))return reply({error:"INVALID_REQUEST"},400);
  const sh={apikey:sourceKey,Authorization:token,"Content-Type":"application/json"};
  const ur=await fetch(sourceUrl+"/auth/v1/user",{headers:sh,redirect:"error",signal:AbortSignal.timeout(10000)});
  if(!ur.ok)return reply({error:"AUTH_FAILED"},401);const user=await ur.json();
  if(!validId(user.id)||user.is_anonymous)return reply({error:"AUTH_FAILED"},401);
  const rr=await fetch(sourceUrl+"/rest/v1/rpc/tl_my_school_roles",{method:"POST",headers:sh,body:"{}",redirect:"error",signal:AbortSignal.timeout(10000)});
  if(!rr.ok)return reply({error:"SCHOOL_DENIED"},403);const roles=await rr.json(),schoolId=b.source_school_id.toLowerCase();
  if(!Array.isArray(roles))return reply({error:"SCHOOL_DENIED"},403);
  const role=["admin","teacher","staff"].find(r=>roles.some(x=>x.school_id===schoolId&&x.school_role===r));
  if(!role)return reply({error:"SCHOOL_DENIED"},403);
  if(role==="staff"&&!["supervision_day","supervision_options","supervision_assign","day","assign"].includes(b.action))return reply({error:"OPS_DENIED"},403);
  if((["direct_cover","cover_plan","review"].includes(b.action)&&role!=="admin")||(["supervision_options","supervision_assign","assign"].includes(b.action)&&!["admin","staff"].includes(role))||(["ack","read"].includes(b.action)&&role!=="teacher"))return reply({error:"OPS_DENIED"},403);
  const sr=await fetch(sourceUrl+"/rest/v1/ts_schools?select=id,is_active&id=eq."+schoolId+"&is_active=eq.true",{headers:sh,redirect:"error",signal:AbortSignal.timeout(10000)});
  if(!sr.ok)return reply({error:"SCHOOL_DENIED"},403);const schools=await sr.json();
  if(!Array.isArray(schools)||!schools.some(s=>s.id===schoolId&&s.is_active===true))return reply({error:"SCHOOL_DENIED"},403);
  const args={p_platform_id:platformId,p_source_school_id:schoolId,p_external_user_id:user.id,p_role:role};let rpc;
  if(b.action==="supervision_day"){
   if(b.date!=null&&!date(b.date))return reply({error:"INVALID_REQUEST"},400);
   rpc="tl_supervision_day";args.p_date=b.date??null;
  }else if(b.action==="supervision_options"||b.action==="supervision_assign"){
   if(!date(b.date)||((b.start_time!=null||b.end_time!=null)&&(!clock(b.start_time)||!clock(b.end_time)))||(b.replaces_id!=null&&!validId(b.replaces_id)))return reply({error:"INVALID_REQUEST"},400);
   if(b.action==="supervision_assign"&&(!validId(b.staff_id)||typeof b.title!=="string"||b.title.trim().length<1||b.title.length>100||typeof b.location!=="string"||b.location.trim().length<1||b.location.length>100))return reply({error:"INVALID_REQUEST"},400);
   rpc=b.action==="supervision_assign"?"tl_supervision_assign":"tl_supervision_options";
   Object.assign(args,{p_date:b.date,p_start_time:b.start_time??null,p_end_time:b.end_time??null,p_replaces_id:b.replaces_id??null});
   if(b.action==="supervision_assign")Object.assign(args,{p_staff_id:b.staff_id,p_title:b.title,p_location:b.location});
  }else if(b.action==="supervision_transition"){
   if(!validId(b.duty_id)||!["ack","complete","cancel"].includes(b.transition))return reply({error:"INVALID_REQUEST"},400);
   if((b.transition==="ack"&&role!=="teacher")||(b.transition==="cancel"&&role!=="admin"))return reply({error:"OPS_DENIED"},403);
   rpc="tl_supervision_transition";Object.assign(args,{p_duty_id:b.duty_id,p_action:b.transition});
  }else if(b.action==="day"){
   if(b.date!=null&&!date(b.date))return reply({error:"INVALID_REQUEST"},400);
   rpc="tl_ops_day";args.p_date=b.date??null;
  }else if(b.action==="cover_plan"){
   if(!date(b.date)||!validId(b.staff_id)||!["absence","permission","official_duty"].includes(b.request_type)||(b.start_time!=null&&!clock(b.start_time))||(b.end_time!=null&&!clock(b.end_time)))return reply({error:"INVALID_REQUEST"},400);
   rpc="tl_ops_cover_plan_v1";Object.assign(args,{p_staff_id:b.staff_id,p_date:b.date,p_request_type:b.request_type,p_start_time:b.start_time??null,p_end_time:b.end_time??null});
  }else if(b.action==="create"||b.action==="direct_cover"){
   if(!date(b.date)||!["absence","permission","official_duty"].includes(b.request_type)||!shortText(b.reason)||(role==="admin"&&!validId(b.staff_id))||((b.start_time!=null||b.end_time!=null)&&(!clock(b.start_time)||!clock(b.end_time))))return reply({error:"INVALID_REQUEST"},400);
   rpc=b.action==="direct_cover"?"tl_ops_admin_direct_cover_v1":"tl_ops_create_request";Object.assign(args,{p_staff_id:role==="admin"?b.staff_id:null,p_date:b.date,p_request_type:b.request_type,p_start_time:b.start_time??null,p_end_time:b.end_time??null,p_reason:b.reason??null});
  }else if(b.action==="review"){
   if(!validId(b.request_id)||!["approve","reject"].includes(b.decision)||!shortText(b.notes))return reply({error:"INVALID_REQUEST"},400);
   rpc="tl_ops_review_request";Object.assign(args,{p_request_id:b.request_id,p_decision:b.decision,p_notes:b.notes??null});
  }else if(b.action==="assign"){
   if(!validId(b.affected_id)||!validId(b.substitute_staff_id)||(b.expected_assignment_id!=null&&!validId(b.expected_assignment_id)))return reply({error:"INVALID_REQUEST"},400);
   rpc="tl_ops_assign_cover";Object.assign(args,{p_affected_id:b.affected_id,p_substitute_staff_id:b.substitute_staff_id,p_expected_assignment_id:b.expected_assignment_id??null});
  }else if(b.action==="read"){
   if(!validId(b.notification_id))return reply({error:"INVALID_REQUEST"},400);
   rpc="tl_ops_read_notice";args.p_notification_id=b.notification_id;
  }else{
   if(!validId(b.assignment_id))return reply({error:"INVALID_REQUEST"},400);
   rpc="tl_ops_ack_cover";args.p_assignment_id=b.assignment_id;
  }
  const result=await fetch(liveUrl+"/rest/v1/rpc/"+rpc,{method:"POST",headers:{apikey:liveKey,Authorization:"Bearer "+liveKey,"Content-Type":"application/json"},body:JSON.stringify(args),redirect:"error",signal:AbortSignal.timeout(30000)});
  if(!result.ok){
   const e=await result.json().catch(()=>({})),known=["OPS_DENIED","OPS_SCHOOL_UNLINKED","OPS_TEACHER_UNLINKED","OPS_TEACHER_DENIED","OPS_INVALID_DATE","OPS_INVALID_TYPE","OPS_INVALID_TIME","OPS_REASON_TOO_LONG","OPS_NOT_INSTRUCTION_DAY","OPS_DUPLICATE_REQUEST","OPS_INVALID_DECISION","OPS_REQUEST_DENIED","OPS_STALE_REQUEST","OPS_NO_PUBLISHED_TIMETABLE","OPS_TIMING_REQUIRED","OPS_COVER_COMPLETED","OPS_SUBSTITUTE_UNAVAILABLE","DUTY_INVALID_DETAILS","DUTY_TEACHER_UNAVAILABLE","DUTY_NOT_ENDED"];
   const code=known.includes(e.message)?e.message:"OPS_FAILED";
   return reply({error:code},["OPS_DENIED","OPS_TEACHER_DENIED","OPS_REQUEST_DENIED","OPS_SCHOOL_UNLINKED","OPS_TEACHER_UNLINKED"].includes(code)?403:409);
  }
  return reply({ok:true,role,source_school_id:schoolId,data:await result.json()});
 }catch{return reply({error:"CONNECTION_FAILED"},503);}
});