import { DurableObject } from "cloudflare:workers";
const owner="5648724515", json=(x,status=200)=>Response.json(x,{status,headers:{"Cache-Control":"no-store"}});
const hash=async s=>Array.from(new Uint8Array(await crypto.subtle.digest("SHA-256",new TextEncoder().encode(s))),x=>x.toString(16).padStart(2,"0")).join("");
export default {async fetch(r,e){
 const path=new URL(r.url).pathname;
 if(path==="/telegram"){
  if(!e.HOOK || r.headers.get("X-Telegram-Bot-Api-Secret-Token")!==e.HOOK)return json({},403);
 }else if(!(await e.LIMIT.limit({key:r.headers.get("cf-connecting-ip")||"unknown"})).success)return json({},429);
 if(path!=="/latest" && r.method!=="POST")return json({},405);
 if(Number(r.headers.get("content-length")||1)>32000)return json({},413);
 return e.DB.getByName("main").fetch(r);
}};
export class Store extends DurableObject{
 async fetch(r){
 const db=this.ctx.storage, path=new URL(r.url).pathname;
 const latest=async()=>await db.get("latest")||{version:"1.1.7",build:200,url:"https://github.com/mendeveloperr/UnityTok-Source/releases/download/v1.1.7/UnityTok-1.1.7-release.ipa",sha:"sha256:46093b356626c1b799af83bea0c6b94200654fda71c3c8fd0e4a54c8e0a85a37"};
 if(path==="/latest"){
  const manual=await latest();
  const cached=await db.get("cache");
  if(cached && cached.until>Date.now())return json(manual.build>=cached.item.build?manual:cached.item);
  try{
   const release=await (await fetch("https://api.github.com/repos/mendeveloperr/UnityTok-Source/releases/latest",{headers:{"User-Agent":"UnityStore"}})).json();
   const v=release.tag_name?.replace(/^v/,"");
   const asset=release.assets?.find(a=>a.name==="UnityTok-"+v+"-release.ipa");
   if(asset && !release.prerelease && /^\d+\.\d+\.\d+$/.test(v)){
    const parts=v.split(".").map(Number);
    const item={version:v,build:200+((parts[0]*100+parts[1]*10+parts[2])-117)*10,url:asset.browser_download_url,sha:asset.digest||""};
    await db.put("cache",{item,until:Date.now()+300000});
    if(item.build>manual.build)return json(item);
   }
  }catch{}
  return json(cached && cached.item.build>manual.build?cached.item:manual);
 }
 const b=await r.json().catch(()=>null);
 if(!b||typeof b!=="object")return json({},400);
 const publish=async(build,version,url)=>{
  if(!Number.isSafeInteger(build)||build<1||!/^\d+\.\d+\.\d+$/.test(version)||version.length>32||!/^https:\/\/[a-z0-9.-]+\/\S+$/i.test(url)||url.length>1024)return false;
  await db.put("latest",{build,version,url});return true;
 };
 if(path==="/telegram"){
  const m=b.message;
  if(!m||m.chat.type!=="private"||!m.from)return json({});
  const uid=String(m.from.id),admin=uid===owner;
  if(await db.get("ban:"+uid))return json({});
  const text=(m.text||m.caption||"").trim(),[cmd,id]=text.split(/\s+/);
  const say=async msg=>{
   const resp=await fetch("https://api.telegram.org/bot"+this.env.TOKEN+"/sendMessage",{method:"POST",headers:{"Content-Type":"application/json"},body:JSON.stringify({chat_id:uid,text:msg,...(msg.startsWith("Код входа")?{reply_markup:{inline_keyboard:[[{text:"Скопировать код",copy_text:{text:msg.split("\n")[1]}}]]}}:{})})});
   return json({},resp.ok?200:502);
  };
  if(cmd==="/start"||cmd==="/login"){
   const code=crypto.randomUUID().replaceAll("-","").slice(0,12);
   await db.put("otp:"+await hash(code),{uid,until:Date.now()+300000});
   await db.setAlarm(Date.now()+301000);
   return say("Код входа в UnityStore на 5 минут\n"+code+"\nВводи его только в UnityStore. Никому не сообщай код.");
  }
  if(!admin)return json({});
  if(cmd==="/admin")return say("/reviews — последние отзывы\n/delete ID — удалить отзыв\n/ban ID — заблокировать\n/unban ID — разблокировать\n/release 210 | 1.1.8 | https://… — обновить ссылку");
  if(cmd==="/reviews")return say([...(await db.list({prefix:"review:",reverse:true,limit:8})).values()].map(x=>x.key+" · "+x.uid+"\n"+x.text).join("\n\n")||"Отзывов пока нет.");
  if(cmd==="/delete"&&/^\d+-[a-f0-9]+$/.test(id)){await db.delete("review:"+id);return say("Готово.");}
  if(["/ban","/unban"].includes(cmd)&&/^[1-9]\d{3,15}$/.test(id)&&id!==owner){
   if(cmd==="/ban")await db.put("ban:"+id,true);else await db.delete("ban:"+id);
   return say(cmd==="/ban"?"Пользователь заблокирован в UnityStore.":"Блокировка снята.");
  }
  if(cmd==="/release"){
   const [build,v,url]=text.slice(8).split("|").map(x=>x.trim());
   return say(await publish(Number(build),v||"",url||"")?"Обновление опубликовано.":"Проверь номер сборки, версию и HTTPS-ссылку.");
  }
  return say("Для прямой загрузки укажи HTTPS-ссылку на IPA через /release.");
 }
 let uid,token;
 if(path==="/login"){
  const key="otp:"+await hash(String(b.code).trim().toLowerCase());
  const entry=await db.transaction(async tx=>{const x=await tx.get(key);if(x)await tx.delete(key);return x});
  if(!entry||entry.until<Date.now())return json({},401);
  uid=entry.uid;token=crypto.randomUUID()+crypto.randomUUID();
 }else{
  const entry=await db.get("session:"+await hash(r.headers.get("authorization")||""));
  if(!entry||entry.until<Date.now())return json({},401);
  uid=entry.uid;
 }
 if(await db.get("ban:"+uid))return json({},403);
 if(token)await db.put("session:"+await hash(token),{uid,until:Date.now()+2592000000});
 if(path==="/login"||path==="/me")return json({uid,admin:uid===owner,token});
 if(path==="/review"){
  const text=String(b.text||"").trim();
  if(!text||text.length>360)return json({},400);
  const key=Date.now()+"-"+crypto.randomUUID().slice(0,6);
  await db.put("review:"+key,{key,text,uid});return json({ok:true});
 }
 if(uid!==owner)return json({},403);
 if(path==="/reviews")return json({items:[...(await db.list({prefix:"review:",reverse:true,limit:100})).values()]});
 if(path==="/delete"){await db.delete("review:"+b.key);return json({ok:true})}
 if(path==="/publish"&&await publish(Number(b.build),String(b.version||""),String(b.url||"")))return json({ok:true});
 return json({},400);
 }
 async alarm(){
  const db=this.ctx.storage;
  for(const prefix of ["otp:","session:"])for(const [k,v] of await db.list({prefix}))if(v.until<Date.now())await db.delete(k);
  await db.setAlarm(Date.now()+3600000);
 }
}
