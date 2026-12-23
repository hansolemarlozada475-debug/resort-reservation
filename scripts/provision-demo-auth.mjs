import {createClient} from '@supabase/supabase-js';
import {randomBytes} from 'node:crypto';
import {open} from 'node:fs/promises';
const url='https://gbhidlaoyvgjzstfigwv.supabase.co';
const key=process.env.SUPABASE_SECRET_KEY||process.env.SUPABASE_SERVICE_ROLE_KEY;
if(key?.startsWith('sb_publishable_'))throw Error('A publishable key cannot provision Auth users.');
if(key&&!key.startsWith('sb_secret_')){let claims;try{claims=JSON.parse(Buffer.from(key.split('.')[1],'base64url').toString());}catch{throw Error('Expected a Supabase secret key or legacy service-role JWT.');}if(claims.role!=='service_role'||(claims.ref&&claims.ref!=='gbhidlaoyvgjzstfigwv'))throw Error('Wrong privileged key role or project.');}
if(!key||process.env.AZURE_PROVISION_CONFIRM!=='gbhidlaoyvgjzstfigwv')throw Error('Set SUPABASE_SECRET_KEY or SUPABASE_SERVICE_ROLE_KEY and explicit project confirmation.');
const db=createClient(url,key,{auth:{persistSession:false,autoRefreshToken:false}});
const {data:manifest,error}=await db.rpc('demo_provision_manifest');if(error)throw Error(error.message);
const users=[];for(let page=1;;page++){const {data,error}=await db.auth.admin.listUsers({page,perPage:100});if(error)throw Error(error.message);users.push(...data.users);if(data.users.length<100)break;}
const limit=Number(process.env.AZURE_BATCH_SIZE||10);if(!Number.isInteger(limit)||limit<1||limit>212)throw Error('Invalid batch size');
const roleFilter=process.env.AZURE_PROVISION_ROLE;
if(roleFilter&&!manifest.some(r=>r.role===roleFilter))throw Error('Unknown role filter');
const selected=manifest.filter(r=>!roleFilter||r.role===roleFilter);
const ordered=[...selected].sort((a,b)=>Number(a.role==='customer')-Number(b.role==='customer')||a.history_id-b.history_id);
const file=await open(process.env.AZURE_CREDENTIAL_FILE||'demo-credentials.private.jsonl','ax',0o600);
let created=0,linked=0;
try{for(const row of ordered){const email='azure-demo-'+row.kind+'-'+row.history_id+'@example.invalid';let user=users.find(u=>u.email===email);if(user){if(user.app_metadata?.azure_demo!==true||user.app_metadata.history_kind!==row.kind||String(user.app_metadata.history_id)!==String(row.history_id))throw Error('Identity collision');}else{if(created>=limit)continue;const password=randomBytes(32).toString('base64url')+'!Aa9';await file.appendFile(JSON.stringify({email,password,role:row.role})+'\n');await file.sync();const {data,error}=await db.auth.admin.createUser({email,password,email_confirm:true,app_metadata:{azure_demo:true,history_kind:row.kind,history_id:row.history_id}});if(error)throw Error('Auth creation failed: '+error.code);user=data.user;created++;await new Promise(resolve=>setTimeout(resolve,1000));}const {error}=await db.rpc('link_demo_auth',{p_user:user.id,p_kind:row.kind,p_id:row.history_id});if(error)throw Error('Link failed: '+error.code);linked++;}}finally{await file.close();}console.log(JSON.stringify({created,linked,existingAuthUsers:users.length}));