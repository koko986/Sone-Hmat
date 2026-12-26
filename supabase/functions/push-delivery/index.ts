import {createClient} from 'npm:@supabase/supabase-js@2.49.8';
import webpush from 'npm:web-push@3.6.7';
import {timingSafeEqual} from 'node:crypto';
import {Buffer} from 'node:buffer';

const db=createClient(Deno.env.get('SUPABASE_URL')!,Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,{auth:{persistSession:false,autoRefreshToken:false}});
const json=(body:unknown,status=200)=>new Response(JSON.stringify(body),{status,headers:{'Content-Type':'application/json'}});
const allowedEndpoint=(endpoint:string)=>{try{const u=new URL(endpoint);return u.protocol==='https:'&&(u.hostname==='fcm.googleapis.com'||u.hostname==='updates.push.services.mozilla.com'||u.hostname==='web.push.apple.com'||u.hostname.endsWith('.notify.windows.com'))}catch{return false}};
Deno.serve(async req=>{
 if(req.method!=='POST')return json({error:'Method not allowed'},405);
 const provided=req.headers.get('x-notify-token')||'';
 if(!/^[a-f0-9]{64}$/i.test(provided))return json({error:'Unauthorized'},401);
 const {data:config,error:configError}=await db.from('push_config').select('public_key,private_key,dispatch_token').eq('id',true).single();
 if(configError||!config||!timingSafeEqual(Buffer.from(provided),Buffer.from(config.dispatch_token)))return json({error:'Unauthorized'},401);
 let id:string;
 try{({job_id:id}=await req.json());if(!/^[0-9a-f-]{36}$/i.test(id))throw Error()}catch{return json({error:'Invalid job'},400)}
 const {data:job,error:claimError}=await db.rpc('claim_push_job',{p_job:id});
 if(claimError)return json({error:'Queue unavailable'},503);
 if(!job)return json({status:'Already handled'});
 try{
  if(Date.now()>=Date.parse('2027-01-28T09:30:00Z')){await db.from('push_jobs').update({status:'sent',updated_at:new Date().toISOString()}).eq('id',id);return json({status:'Closed'})}
  if(job.conversation_id){
   const {data:c}=await db.from('conversations').select('user_a,user_b').eq('id',job.conversation_id).single();
   if(!c||![c.user_a,c.user_b].includes(job.user_id))throw Error('Invalid conversation');
   const [{data:blocks},{data:suspended}]=await Promise.all([db.from('blocks').select('blocker').or(`and(blocker.eq.${c.user_a},blocked.eq.${c.user_b}),and(blocker.eq.${c.user_b},blocked.eq.${c.user_a})`).limit(1),db.from('profiles').select('id').in('id',[c.user_a,c.user_b]).eq('suspended',true).limit(1)]);
   if(blocks?.length||suspended?.length){await db.from('push_jobs').update({status:'sent',updated_at:new Date().toISOString()}).eq('id',id);return json({status:'Contact unavailable'})}
  }
  const {data:subscriptions,error}=await db.from('push_subscriptions').select('endpoint,subscription').eq('user_id',job.user_id);
  if(error)throw error;
  webpush.setVapidDetails('https://sone-hmat.vercel.app',config.public_key,config.private_key);
  const payload=JSON.stringify({title:job.kind==='match'?'You have a new match':job.kind==='test'?'Notifications are working':'New message on Sone Hmat',body:job.kind==='match'?'Your next conversation is ready. Say hello.':job.kind==='test'?'This device can receive Sone Hmat notifications.':'Open your conversation to read it.',url:job.conversation_id?'/#chat/'+job.conversation_id:'/#settings',tag:job.conversation_id||'notification-test'});
  let failures=0,accepted=0,expired=0;
  for(const sub of subscriptions||[]){
   if(!allowedEndpoint(sub.endpoint))continue;
   try{await webpush.sendNotification(sub.subscription,payload,{TTL:3600,urgency:'normal',timeout:8000});accepted++}catch(e){if([404,410].includes(Number(e.statusCode))){expired++;await db.from('push_subscriptions').delete().eq('endpoint',sub.endpoint)}else failures++}
  }
  await db.from('push_jobs').update({status:failures?(job.attempts>=3?'failed':'pending'):'sent',updated_at:new Date().toISOString()}).eq('id',id);
  return json({status:failures?'Retry scheduled':accepted?'Accepted by push service':'No active subscriptions',accepted,expired});
 }catch{
  await db.from('push_jobs').update({status:job.attempts>=3?'failed':'pending',updated_at:new Date().toISOString()}).eq('id',id);
  return json({error:'Delivery will retry'},503);
 }
});
