const assert=require('node:assert/strict');
const fs=require('node:fs');const vm=require('node:vm');
const api=require(fs.existsSync(__dirname+'/tamkeen-library-completion.js')?'./tamkeen-library-completion.js':'../../tamkeen-library-completion.js');
const fixture=[{academic_year:'1448',semester:2,department_code:'national',stage:'primary',grade_number:4,subject_name:'رياضيات',is_lesson:true,book_verified:1,curriculum_catalog:1,curriculum_verified:0,specification_verified:0},{academic_year:'1448',semester:2,department_code:'national',stage:'primary',grade_number:4,subject_name:'النشاط',is_lesson:false,book_verified:0},{academic_year:'1448',semester:2,department_code:'international',stage:'primary',grade_number:4,subject_name:'Math',is_lesson:true,book_verified:0}];
assert.equal(api.summarize(fixture).total,3);
assert.equal(api.summarize(fixture).nonLesson,1);
assert.equal(api.summarize(fixture).counts.book.matched,1);
assert.equal(api.summarize(fixture).counts.book.missing,1);
assert.equal(api.summarize(fixture).counts.curriculum.unverified,1);
assert.equal(api.selectRows(fixture,{department:'national',missing:'specification'}).length,1);
assert.equal(api.selectRows(fixture,{term:'1448|1'}).length,0);
const school='5adeccd8-2ec1-43b8-819a-3d0e7c14595d',other='5e196ab7-11e4-46d0-9957-e1ccc4b8c498',user='11111111-1111-4111-8111-111111111111';
const env={TAMKEEN_SOURCE_URL:'https://source.invalid',TAMKEEN_SOURCE_ANON_KEY:'test-only',SUPABASE_URL:'https://live.invalid',SUPABASE_SERVICE_ROLE_KEY:'test-only'};
let handler,role='admin',validUser=true,isActive=true,calls=[];
const fetch=async(url,opts)=>{
 calls.push(url);
 if(url.endsWith('/auth/v1/user'))return validUser?Response.json({id:user,is_anonymous:false}):Response.json({}, {status:401});
 if(url.includes('tl_my_school_roles'))return Response.json([{school_id:school,school_role:role}]);
 if(url.includes('ts_schools'))return Response.json([{id:school,is_active:isActive}]);
 if(url.includes('/rpc/tl_library_completion_v1')){assert.equal(JSON.parse(opts.body).p_external_school_id,school);return Response.json({school_code:'qodrat-national',rows:fixture});}
 throw Error('unexpected URL');
};
vm.runInNewContext(fs.readFileSync(__dirname+'/index.ts','utf8'),{Deno:{serve:f=>handler=f,env:{get:k=>env[k]}},Response,fetch,AbortSignal,JSON,Array,Object,RegExp});
const send=(id=school,token='Bearer test-only',origin='https://ali400483-cpu.github.io',action='list')=>handler(new Request('https://edge.invalid',{method:'POST',headers:{Origin:origin,...(token?{Authorization:token}:{})},body:JSON.stringify({source_school_id:id,action})}));
(async()=>{
 let res=await send(school,null);assert.equal(res.status,401);assert.equal(calls.length,0);
 res=await send(school,'Bearer test-only','https://wrong.invalid');assert.equal(res.status,403);assert.equal(calls.length,0);
 res=await send(school,'Bearer test-only','https://ali400483-cpu.github.io','publish');assert.equal(res.status,400);assert.equal(calls.length,0);
 validUser=false;res=await send();assert.equal(res.status,401);validUser=true;calls=[];
 role='teacher';res=await send();assert.equal(res.status,403);assert.equal(calls.length,2);role='admin';calls=[];
 res=await send(other);assert.equal(res.status,403);assert.equal(calls.length,2);calls=[];
 isActive=false;res=await send();assert.equal(res.status,403);assert.equal(calls.length,3);isActive=true;calls=[];
 res=await send();assert.equal(res.status,200);assert.equal((await res.json()).data.rows.length,3);assert.equal(calls.length,4);
 console.log('PASS: 7 report/filter assertions; 8 gateway cases (no network or data writes).');
})().catch(e=>{console.error(e);process.exitCode=1});
