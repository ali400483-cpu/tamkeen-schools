import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { pathToFileURL } from "node:url";
import { resolve } from "node:path";
const root=resolve(process.env.EDGE_DIR||"");
const container=process.env.POSTGRES_CONTAINER||"";
assert.match(container,/^[a-f0-9]{12,64}$/);
assert.ok(process.env.EDGE_DIR);
const id=n=>"00000000-0000-4000-8000-"+String(n).padStart(12,"0");
const rpcArgs={
 tl_ops_day_selected_v2:{p_date:"date"},
 tl_ops_cover_plan_selected_v2:{p_staff_id:"uuid",p_date:"date",p_request_type:"text",p_start_time:"time",p_end_time:"time"},
 tl_ops_admin_direct_cover_selected_v2:{p_staff_id:"uuid",p_date:"date",p_request_type:"text",p_start_time:"time",p_end_time:"time",p_reason:"text",p_choices:"jsonb"},
 tl_ops_sign_cover_v2:{p_assignment_id:"uuid"},
 tl_ops_ack_cover:{p_assignment_id:"uuid"},
 tl_ops_assign_cover:{p_affected_id:"uuid",p_substitute_staff_id:"uuid",p_expected_assignment_id:"uuid"}
};
const base={p_platform_id:"uuid",p_source_school_id:"uuid",p_external_user_id:"uuid",p_role:"text"};
function sql(query,service=false){
 const r=spawnSync("docker",["exec","-i",container,"psql","-X","-qAt","--set=ON_ERROR_STOP=1","-U","postgres","-d","coverage_fixture"],{input:(service?"SET ROLE service_role;\n":"")+query+";\n",encoding:"utf8",timeout:15000});
 if(r.error)throw r.error;
 return {ok:r.status===0,out:r.stdout.trim(),err:r.stderr.trim()};
}
const date=sql("SELECT ((now() at time zone 'Asia/Riyadh')::date+1)::text").out;
assert.match(date,/^\d{4}-\d{2}-\d{2}$/);
const literal=(v,type)=>v===null?"NULL::"+type:"'"+(type==="jsonb"?JSON.stringify(v):String(v)).replaceAll("'","''")+"'::"+type;
const denied=(code,status)=>Response.json({error:code},{status});
let registered=[];
const calls=[];
const accounts=new Map();
for(let i=1;i<=2;i++){
 const k=(i-1)*1000,school=id(k+20);
 for(const [role,actor] of [["admin",30],["teacher1",111],["teacher2",112],["target",110],["staff",120]])accounts.set(i+":"+role,{i,school,id:id(k+actor),role:role==="admin"||role==="staff"?role:"teacher"});
}
globalThis.Deno={env:{get:k=>({TAMKEEN_SOURCE_URL:"https://source-one.invalid",TAMKEEN_SOURCE_ANON_KEY:"fixture-source",SUPABASE_URL:"https://live-fixture.invalid",SUPABASE_SERVICE_ROLE_KEY:"fixture-service"})[k]},serve:handler=>registered.push(handler)};
globalThis.fetch=async (url,opt={})=>{
 const u=new URL(url);const h=new Headers(opt.headers);const path=u.pathname;
 if(u.hostname==="source-one.invalid"||u.hostname==="source-two.invalid"){
  const i=u.hostname==="source-one.invalid"?1:2;
  assert.equal(h.get("apikey"),"fixture-source");
  const a=accounts.get((h.get("Authorization")||"").replace(/^Bearer /,""));
  if(!a||a.i!==i)return denied("fixture_auth_failed",401);
  if(path==="/auth/v1/user")return Response.json({id:a.id,is_anonymous:false});
  if(path==="/rest/v1/rpc/"+(i===1?"tl_my_school_roles":"t360_live_my_school_roles_v1"))return Response.json([{school_id:a.school,school_role:a.role}]);
  if(path==="/rest/v1/ts_schools"&&i===1)return Response.json(u.searchParams.get("id")==="eq."+a.school?[{id:a.school,is_active:true}]:[]);
  throw Error("Unexpected source endpoint "+path);
 }
 if(u.hostname!=="live-fixture.invalid")throw Error("Unexpected hostname; no external network allowed");
 assert.equal(h.get("apikey"),"fixture-service");
 assert.equal(h.get("Authorization"),"Bearer fixture-service");
 assert.equal(opt.method,"POST");
 const name=path.split("/").pop();assert.ok(Object.hasOwn(rpcArgs,name),"Unknown RPC "+name);
 const args=JSON.parse(opt.body),params={...base,...rpcArgs[name]};
 assert.deepEqual(Object.keys(args).sort(),Object.keys(params).sort());
 calls.push({name,args});
 const q="SELECT public."+name+"("+Object.entries(params).map(([key,type])=>key+"=>"+literal(args[key],type)).join(",")+")";
 const result=sql(q,true);
 if(!result.ok){const m=result.err.match(/ERROR:\s+([^\r\n]+)/);if(!m)throw Error(result.err);return Response.json({message:m[1].trim()},{status:400});}
 return Response.json(JSON.parse(result.out));
};
await import(pathToFileURL(resolve(root,"tamkeen-live-operations/index.ts")).href);
await import(pathToFileURL(resolve(root,"teacher360-live/index.ts")).href);
assert.equal(registered.length,2);
async function req(i,who,data,expected=200,code=null,opts={}){
 const endpoint=i===1?"tamkeen-live-operations":"teacher360-live/operations";
 const headers={"Content-Type":"application/json",Origin:i===1?"https://tamkeen-schools.com":"https://ibn-roshd.tamkeen-schools.com"};
 if(who!==null)headers.Authorization="Bearer "+who;
 Object.assign(headers,opts.headers||{});
 const res=await registered[i-1](new Request("https://fixture.invalid/functions/v1/"+endpoint,{method:"POST",headers,body:JSON.stringify(data)}));
 const value=await res.json();
 assert.equal(res.status,expected,JSON.stringify({data,value}));
 if(code)assert.equal(value.error,code);
 if(expected===200){assert.equal(value.ok,true);assert.equal(value.source_school_id,data.source_school_id);}
 return value;
}
for(let i=1;i<=2;i++){
 const k=(i-1)*1000,other=(2-i)*1000,school=id(k+20),otherSchool=id(other+20),target=id(k+100),b1=id(k+101),b2=id(k+102);
 const basePayload={source_school_id:school,date,staff_id:target,request_type:"absence",start_time:null,end_time:null};
 const admin=i+":admin",recipient=i+":teacher2",wrong=i+":teacher1";
 const planPayload={...basePayload,action:"cover_plan"};
 await req(i,null,planPayload,401,"AUTH_REQUIRED");
 await req(i,"bogus",planPayload,401,"AUTH_FAILED");
 await req(i,admin,{...planPayload,source_school_id:otherSchool},403,"SCHOOL_DENIED");
 await req(i,wrong,planPayload,403,"OPS_DENIED");
 await req(i,admin,planPayload,403,"ORIGIN_DENIED",{headers:{Origin:"https://unauthorized.invalid"}});
 const plan=(await req(i,admin,planPayload)).data;
 assert.equal(plan.selection_ready,true);assert.equal(plan.lessons.length,2);assert.equal(plan.timing_ready,true);
 assert.ok(plan.lessons.every(l=>l.candidates.some(c=>c.staff_id===b2)&&l.candidates.some(c=>c.staff_id===b1)&&!l.elapsed));
 assert.ok(plan.lessons.every(l=>!l.candidates.some(c=>c.staff_id===id(other+102))));
 const choices=[{session_id:id(k+200),staff_id:b2},{session_id:id(k+201),staff_id:null}];
 const selected={...basePayload,action:"direct_cover_selected",reason:null,choices};
 await req(i,wrong,{...selected,role:"admin",p_role:"admin"},403,"OPS_DENIED");
 await req(i,admin,{...selected,choices:[choices[0],choices[0]]},400,"INVALID_REQUEST");
 await req(i,admin,{...selected,choices:[choices[0],{...choices[1],staff_id:id(other+102)}]},409,"OPS_SUBSTITUTE_UNAVAILABLE");
 const afterFailure=(await req(i,admin,{source_school_id:school,date,action:"day"})).data;
 assert.equal(afterFailure.requests.length,0,"failed mutation did not create absence");
 const result=(await req(i,admin,selected)).data;
 assert.equal(result.covered,1);assert.equal(result.uncovered,1);
 const data=(await req(i,admin,{source_school_id:school,date,action:"day"})).data;
 assert.equal(data.requests.length,1);
 const af=data.requests[0].affected.find(a=>a.assignment);
 assert.equal(af.assignment.staff_id,b2);
 const assignmentId=af.assignment.id;
 assert.deepEqual(data.coverage_signatures,{});
 const teacherDay=(await req(i,recipient,{source_school_id:school,date,action:"day"})).data;
 assert.ok(teacherDay.assignments.some(a=>a.id===assignmentId));
 assert.ok(teacherDay.due_notifications.some(n=>n.assignment_id===assignmentId));
 const sign={source_school_id:school,action:"sign_cover",assignment_id:assignmentId};
 await req(i,admin,sign,403,"OPS_DENIED");
 await req(i,wrong,sign,403,"OPS_REQUEST_DENIED");
 await req(i,recipient,{...sign,source_school_id:otherSchool},403,"SCHOOL_DENIED");
 await req(i,recipient,{...sign,action:"ack"});
 assert.deepEqual((await req(i,admin,{source_school_id:school,date,action:"day"})).data.coverage_signatures,{});
 const signed=(await req(i,recipient,sign)).data;
 const again=(await req(i,recipient,sign)).data;
 assert.equal(signed.signed_at,again.signed_at);
 const day=(await req(i,admin,{source_school_id:school,date,action:"day"})).data;
 assert.equal(day.coverage_signatures[assignmentId],signed.signed_at);
 const wrongDay=(await req(i,wrong,{source_school_id:school,date,action:"day"})).data;
 assert.equal(wrongDay.coverage_signatures[assignmentId],undefined);
 // Replacement is a new assignment. A cancelled receipt must not migrate to it.
 const replacement=(await req(i,admin,{source_school_id:school,action:"assign",affected_id:af.id,substitute_staff_id:b1,expected_assignment_id:assignmentId})).data;
 assert.notEqual(replacement.assignment_id,assignmentId);
 const newDay=(await req(i,admin,{source_school_id:school,date,action:"day"})).data;
 assert.equal(newDay.coverage_signatures[replacement.assignment_id],undefined);
 assert.equal(newDay.coverage_signatures[assignmentId],undefined);
 console.log("Synthetic school "+i+": Edge authentication, explicit selection, rollback, notification, signature and reassignment passed");
}
assert.ok(calls.some(x=>x.name==="tl_ops_admin_direct_cover_selected_v2"));
console.log("Both gateway routes passed against disposable PostgreSQL under service_role");
