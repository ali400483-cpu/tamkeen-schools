// Read-only endpoint. Validates the source project session and school admin role.
Deno.serve(async req => {
  const origin="https://ali400483-cpu.github.io";
  const headers={"Access-Control-Allow-Origin":origin,"Access-Control-Allow-Headers":"authorization, apikey, content-type, x-client-info","Access-Control-Allow-Methods":"POST, OPTIONS","Cache-Control":"no-store","Vary":"Origin"};
  const reply=(data,status=200)=>Response.json(data,{status,headers});
  if(req.headers.get("Origin")&&req.headers.get("Origin")!==origin)return reply({error:"ORIGIN_DENIED"},403);
  if(req.method==="OPTIONS")return new Response(null,{status:204,headers});
  if(req.method!=="POST")return reply({error:"METHOD_DENIED"},405);
  const token=req.headers.get("Authorization");
  if(!token||!/^Bearer \S+$/i.test(token))return reply({error:"AUTH_REQUIRED"},401);
  const sourceUrl=Deno.env.get("TAMKEEN_SOURCE_URL"),sourceKey=Deno.env.get("TAMKEEN_SOURCE_ANON_KEY"),liveUrl=Deno.env.get("SUPABASE_URL"),liveKey=Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if(!sourceUrl||!sourceKey||!liveUrl||!liveKey)return reply({error:"NOT_CONFIGURED"},503);
  const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
  const validId=x=>typeof x==="string"&&uuid.test(x);
  try {
    let body;
    try {const raw=await req.text();if(raw.length>4000)return reply({error:"INVALID_REQUEST"},400);body=JSON.parse(raw);}catch{return reply({error:"INVALID_REQUEST"},400);}
    if(!body||typeof body!=="object"||Array.isArray(body)||!validId(body.source_school_id)||body.action!=="list")return reply({error:"INVALID_REQUEST"},400);
    const schoolId=body.source_school_id.toLowerCase(),sourceHeaders={apikey:sourceKey,Authorization:token,"Content-Type":"application/json"};
    const userResult=await fetch(sourceUrl+"/auth/v1/user",{headers:sourceHeaders,redirect:"error",signal:AbortSignal.timeout(10000)});
    if(!userResult.ok)return reply({error:"AUTH_FAILED"},401);
    const user=await userResult.json();
    if(!validId(user.id)||user.is_anonymous)return reply({error:"AUTH_FAILED"},401);
    const roleResult=await fetch(sourceUrl+"/rest/v1/rpc/tl_my_school_roles",{method:"POST",headers:sourceHeaders,body:"{}",redirect:"error",signal:AbortSignal.timeout(10000)});
    if(!roleResult.ok)return reply({error:"SCHOOL_DENIED"},403);
    const roles=await roleResult.json();
    if(!Array.isArray(roles)||!roles.some(r=>r.school_id===schoolId&&r.school_role==="admin"))return reply({error:"SCHOOL_DENIED"},403);
    const schoolResult=await fetch(sourceUrl+"/rest/v1/ts_schools?select=id,is_active&id=eq."+schoolId+"&is_active=eq.true",{headers:sourceHeaders,redirect:"error",signal:AbortSignal.timeout(10000)});
    if(!schoolResult.ok)return reply({error:"SCHOOL_DENIED"},403);
    const schools=await schoolResult.json();
    if(!Array.isArray(schools)||!schools.some(s=>s.id===schoolId&&s.is_active===true))return reply({error:"SCHOOL_DENIED"},403);
    const result=await fetch(liveUrl+"/rest/v1/rpc/tl_library_completion_v1",{method:"POST",headers:{apikey:liveKey,Authorization:"Bearer "+liveKey,"Content-Type":"application/json"},body:JSON.stringify({p_platform_id:"f01cc882-3332-4158-b5da-b58ed2e5930f",p_external_school_id:schoolId}),redirect:"error",signal:AbortSignal.timeout(15000)});
    if(!result.ok)return reply({error:"REPORT_FAILED"},503);
    const data=await result.json();
    if(!data||data.error)return reply({error:"SCHOOL_DENIED"},403);
    if(!Array.isArray(data.rows))return reply({error:"REPORT_FAILED"},503);
    return reply({ok:true,source_school_id:schoolId,data});
  }catch{return reply({error:"CONNECTION_FAILED"},503);}
});
