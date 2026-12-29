import bridge from "./bridge.ts";
import operations from "./operations.ts";
import fieldReport from "./field-report.ts";
import periodSettings from "./period-settings.ts";
const routes: Record<string,(request: Request)=>Promise<Response>> = {"bridge":bridge,"operations":operations,"field-report":fieldReport,"period-settings":periodSettings};
Deno.serve(async (req: Request) => {
  const allowedOrigins = new Set(["https://ali400483-cpu.github.io", "https://ibn-roshd.tamkeen-schools.com"]);
  const origin = req.headers.get("Origin") || "https://ali400483-cpu.github.io";
const headers = {"Access-Control-Allow-Origin":allowedOrigins.has(origin)?origin:"https://ali400483-cpu.github.io","Access-Control-Allow-Headers":"authorization, apikey, content-type, x-client-info","Access-Control-Allow-Methods":"POST, OPTIONS","Cache-Control":"no-store","Vary":"Origin"};
const reply = (data: object,status:number) => Response.json(data,{status,headers});
  if (!allowedOrigins.has(origin)) return reply({error:"ORIGIN_DENIED"},403);
  if (req.method==="OPTIONS") return new Response(null,{status:204,headers});
  if (req.method!=="POST") return reply({error:"METHOD_DENIED"},405);
  if (!/^Bearer \S+$/i.test(req.headers.get("Authorization")||"")) return reply({error:"AUTH_REQUIRED"},401);
  const path = new URL(req.url).pathname.split("/").filter(Boolean).pop()||"";
  if (!Object.hasOwn(routes,path)) return reply({error:"INVALID_SERVICE"},400);
  // Apply a streaming body limit before handing over to the service.
  const limit=12000; const reader=req.body?.getReader(); if(!reader)return reply({error:"INVALID_REQUEST"},400);
  let total=0;const chunks: Uint8Array[]=[];
  try {for(;;){const part=await reader.read();if(part.done)break;total+=part.value.byteLength;if(total>limit){await reader.cancel();return reply({error:"INVALID_REQUEST"},413);}chunks.push(part.value);}}
  catch{return reply({error:"INVALID_REQUEST"},400);}
  const raw=new Uint8Array(total);let offset=0;for(const chunk of chunks){raw.set(chunk,offset);offset+=chunk.byteLength;}
  return await routes[path](new Request(req.url,{method:"POST",headers:req.headers,body:raw}));
});