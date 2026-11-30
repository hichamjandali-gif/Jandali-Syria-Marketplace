/* Jandali Market cloud layer — original React interface remains intact. */
(function(){
"use strict";
const URL="https://xhyobwcaljmoakyvjajb.supabase.co", KEY="sb_publishable_ck3rZzTMrKcdfMSKRj-N_w_Ij_oOHJP";
const db=window.supabase&&window.supabase.createClient(URL,KEY,{auth:{persistSession:true,autoRefreshToken:true}});
const safe=x=>String(x??"").replace(/[&<>"']/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]));
let user=null,change=()=>{},panel=null;
const notify=s=>{const el=document.getElementById("market-notice");if(el){el.textContent=s;el.style.display="block";}else alert(s)};
const error=e=>{
 const message=e?.message||String(e||"تعذر إتمام العملية");
 const code=e?.code||(typeof e?.error==="string"?e.error:"");
 const status=e?.statusCode||e?.status||"";
 const details=e?.details||e?.hint||"";
 notify("⚠️ "+message+(code?"\nرمز الخطأ: "+code:"")+(status?"\nHTTP: "+status:"")+(details?"\nتفاصيل: "+details:""));
};
function modal(html){document.getElementById("market-modal")?.remove();const el=document.createElement("div");el.id="market-modal";el.setAttribute("dir","rtl");el.innerHTML='<div class="market-panel"><button class="market-close" type="button" aria-label="إغلاق">✕</button><div id="market-notice" role="status" style="display:none"></div>'+html+'</div>';document.body.appendChild(el);el.querySelector(".market-close").onclick=()=>el.remove();el.onclick=e=>{if(e.target===el)el.remove()};panel=el;return el}
const styles=document.createElement("style");styles.textContent='#market-modal{position:fixed;inset:0;z-index:99999;background:#0009;display:flex;align-items:center;justify-content:center;padding:12px;box-sizing:border-box;font-family:system-ui,Tahoma}#market-modal .market-panel{background:#fff;color:#222;border-radius:22px;width:min(100%,520px);max-height:90vh;overflow:auto;padding:20px;box-sizing:border-box;box-shadow:0 12px 40px #0004}#market-modal h2{font-weight:900;font-size:21px;margin:10px 0}#market-modal input,#market-modal textarea{display:block;width:100%;box-sizing:border-box;border:1px solid #bbb;border-radius:12px;padding:12px;margin:8px 0;font-size:16px}#market-modal button{border:1px solid #ddd;border-radius:12px;padding:10px 14px;margin:4px;background:#f5f5f5;color:#222}#market-modal button.primary{background:#42a750;color:white;border:0}#market-modal .market-close{float:left}#market-notice{padding:10px;background:#fff4d4;border-radius:9px;white-space:pre-wrap}#market-modal .item{padding:12px;border:1px solid #ddd;border-radius:12px;margin:10px 0}#market-modal img{width:90px;height:80px;object-fit:cover;border-radius:9px}';document.head.appendChild(styles);
async function requireLogin(){if(user)return true;authModal();return false}
function authModal(){const el=modal('<h2>حسابي في سوق هشام جندالي</h2><p>سجّل بالبريد الإلكتروني لتتمكن من نشر إعلان ومراسلة البائعين.</p><form id="market-auth-form"><input name="email" type="email" autocomplete="email" placeholder="البريد الإلكتروني" required><div style="position:relative;width:100%"><input id="market-auth-password" name="password" type="password" minlength="6" autocomplete="current-password" placeholder="كلمة المرور (6 أحرف على الأقل)" required style="padding-left:54px"><button id="market-password-toggle" type="button" aria-label="إظهار كلمة المرور" style="position:absolute;left:7px;top:50%;transform:translateY(-50%);margin:0;padding:7px 10px;border:0;background:transparent;font-size:19px;line-height:1;cursor:pointer">👁</button></div><button class="primary" name="mode" value="login">تسجيل الدخول</button><button name="mode" value="signup">إنشاء حساب جديد</button></form><p>قد تحتاج إلى تأكيد البريد الإلكتروني من الرسالة المرسلة إليك.</p>');const passwordInput=el.querySelector("#market-auth-password"),toggle=el.querySelector("#market-password-toggle");toggle.onclick=()=>{const visible=passwordInput.type==="password";passwordInput.type=visible?"text":"password";toggle.textContent=visible?"🙈":"👁";toggle.setAttribute("aria-label",visible?"إخفاء كلمة المرور":"إظهار كلمة المرور")};el.querySelector("form").onsubmit=async e=>{e.preventDefault();const btn=e.submitter;btn.disabled=true;const f=new FormData(e.target),email=f.get("email"),password=f.get("password");try{const r=btn.value==="signup"?await db.auth.signUp({email,password}):await db.auth.signInWithPassword({email,password});if(r.error)throw r.error;if(btn.value==="signup"&&!r.data.session)notify("أُرسل طلب إنشاء الحساب. افتح بريدك لتأكيده ثم سجّل الدخول.");else{el.remove();notify("تم تسجيل الدخول")}}catch(err){error(err)}finally{btn.disabled=false}}}
async function account(){if(!db)return error("الاتصال بالسوق غير متاح");if(!user)return authModal();const el=modal('<h2>حسابي</h2><p>البريد: <b>'+safe(user.email)+'</b></p><p>هذا حساب حقيقي. لا توجد شارة توثيق ما لم يتم التحقق فعلاً.</p><button id="market-mine" class="primary">إعلاناتي المنشورة</button><button id="market-chats">الرسائل الخاصة</button><button id="market-signout">تسجيل الخروج</button>');el.querySelector("#market-signout").onclick=async()=>{let r=await db.auth.signOut();if(r.error)return error(r.error);el.remove()};el.querySelector("#market-mine").onclick=mine;el.querySelector("#market-chats").onclick=chats}
function toUI(x){const photos=Array.isArray(x.photo_urls)?x.photo_urls.filter(url=>typeof url==="string"&&url.trim()):[];return {id:x.id,listingId:x.id,cloud:true,ownerId:x.owner_id,categoryId:x.category,title:x.title,price:x.price==null?"حسب الاتفاق":x.price+" "+(x.currency==="USD"?"$":"ل.س"),priceNum:Number(x.price)||0,city:x.city+(x.district?" - "+x.district:""),lat:x.lat==null?null:Number(x.lat),lng:x.lng==null?null:Number(x.lng),emoji:"📦",bg:"#F6F5F1",desc:x.description,date:"الآن",seller:"مستخدم السوق",phone:x.contact_phone||"",isFree:x.price===0,images:photos,localOwner:!!user&&x.owner_id===user.id,status:x.status}}

async function listings(){if(!db)throw Error("تعذر تحميل اتصال Supabase");const r=await db.from("market_listings").select("*").eq("status","active").order("created_at",{ascending:false}).limit(200);if(r.error)throw r.error;return (r.data||[]).map(toUI)}
async function publish(ad){
 if(!db)throw Error("تعذر تحميل اتصال Supabase");
 if(!user){authModal();throw Error("سجّل الدخول أولاً، ثم انشر إعلانك")}
 const listingId=crypto.randomUUID(),urls=[],storagePaths=[];
 const photos=Array.isArray(ad.images)?ad.images:[];
 const uploadResults=new Array(photos.length);
 let nextPhoto=0;
 const uploadWorker=async()=>{
  while(true){
   const index=nextPhoto++;
   if(index>=photos.length)return;
   try{
    const src=photos[index];
    if(typeof src!=="string"||!(/^(blob:|data:image\/)/i).test(src))throw Error("الصورة المضغوطة غير جاهزة للرفع");
    const blob=await(await fetch(src)).blob();
    if(blob.size>=2*1024*1024)throw Error("تعذر ضغط الصورة إلى أقل من 2 ميغابايت؛ أعد اختيار الصورة");
    const mime=blob.type==="image/png"?"png":blob.type==="image/webp"?"webp":"jpg";
    const name=user.id+"/"+listingId+"/"+crypto.randomUUID()+"."+mime;
    const uploaded=await db.storage.from("market-photos").upload(name,blob,{contentType:blob.type||"image/jpeg",upsert:false});
    if(uploaded.error)throw uploaded.error;
    uploadResults[index]={ok:true,path:name,url:db.storage.from("market-photos").getPublicUrl(name).data.publicUrl};
   }catch(error){
    uploadResults[index]={ok:false,error};
   }
  }
 };
 await Promise.all(Array.from({length:Math.min(4,photos.length)},()=>uploadWorker()));
 for(const result of uploadResults){
  if(result?.ok){storagePaths.push(result.path);urls.push(result.url);}
 }
 const failedUpload=uploadResults.find(result=>!result?.ok);
 if(failedUpload){
  if(storagePaths.length)await db.storage.from("market-photos").remove(storagePaths).catch(()=>{});
  throw failedUpload.error;
 }
 const row={id:listingId,owner_id:user.id,title:ad.title,description:ad.desc||ad.title,category:ad.categoryId,city:ad.city,lat:typeof ad.lat==="number"&&Number.isFinite(ad.lat)?ad.lat:null,lng:typeof ad.lng==="number"&&Number.isFinite(ad.lng)?ad.lng:null,contact_phone:ad.phone||null,district:ad.district||null,price:ad.isFree?0:(ad.priceNum||null),currency:ad.price?.includes("$")?"USD":"SYP",photo_urls:urls};
 const saved=await db.from("market_listings").insert(row).select("id,photo_urls").single();
 if(saved.error){
  if(storagePaths.length)await db.storage.from("market-photos").remove(storagePaths).catch(()=>{});
  throw saved.error;
 }
 return saved.data.id;
}
async function mine(){if(!await requireLogin())return;const r=await db.from("market_listings").select("*").eq("owner_id",user.id).order("created_at",{ascending:false});if(r.error)return error(r.error);const el=modal('<h2>إعلاناتي الحقيقية</h2>'+(r.data.length?r.data.map(x=>'<div class="item"><b>'+safe(x.title)+'</b><p>'+safe(x.city)+' — '+safe(x.status)+'</p><button data-close="'+safe(x.id)+'">تم البيع / إيقاف الإعلان</button><button data-delete="'+safe(x.id)+'">حذف الإعلان</button></div>').join(""):"<p>لا توجد إعلانات منشورة من حسابك.</p>"));el.querySelectorAll("[data-close]").forEach(b=>b.onclick=async()=>{if(!confirm("إيقاف الإعلان؟"))return;const q=await db.from("market_listings").update({status:"closed"}).eq("id",b.dataset.close).eq("owner_id",user.id);if(q.error)return error(q.error);await mine();change()});el.querySelectorAll("[data-delete]").forEach(b=>b.onclick=async()=>{if(!confirm("حذف الإعلان نهائياً؟"))return;const q=await db.from("market_listings").delete().eq("id",b.dataset.delete).eq("owner_id",user.id);if(q.error)return error(q.error);await mine();change()})}
async function contact(ad){if(!await requireLogin())return;if(!ad.cloud)return notify("هذه ليست قائمة منشورة على الخادم");if(ad.ownerId===user.id)return notify("هذا إعلانك");let r=await db.from("market_conversations").select("id").eq("listing_id",ad.id).eq("buyer_id",user.id).maybeSingle();if(r.error)return error(r.error);let id=r.data?.id;if(!id){let q=await db.from("market_conversations").insert({listing_id:ad.id,buyer_id:user.id,seller_id:ad.ownerId}).select("id").single();if(q.error)return error(q.error);id=q.data.id}thread(id)}
async function chats(){if(!await requireLogin())return;let r=await db.from("market_conversations").select("id,listing_id,created_at").or("buyer_id.eq."+user.id+",seller_id.eq."+user.id).order("created_at",{ascending:false});if(r.error)return error(r.error);const el=modal('<h2>الرسائل الخاصة</h2>'+(r.data.length?r.data.map(x=>'<div class="item"><button data-chat="'+safe(x.id)+'">محادثة حول إعلان — '+safe(new Date(x.created_at).toLocaleDateString("ar"))+'</button></div>').join(""):"<p>لا توجد محادثات بعد.</p>"));el.querySelectorAll("[data-chat]").forEach(b=>b.onclick=()=>thread(b.dataset.chat))}
async function thread(id){if(!await requireLogin())return;const el=modal('<h2>محادثة خاصة</h2><div id="market-thread">جار التحميل...</div><form id="market-send"><textarea required maxlength="3000" placeholder="اكتب رسالتك"></textarea><button class="primary">إرسال</button></form>');async function load(){let r=await db.from("market_messages").select("sender_id,body,created_at").eq("conversation_id",id).order("created_at",{ascending:true}).limit(200);if(r.error)return error(r.error);if(el.isConnected)el.querySelector("#market-thread").innerHTML=r.data.map(x=>'<div class="item" style="background:'+(x.sender_id===user.id?"#e7f5ea":"#f5f5f5")+'">'+safe(x.body)+'</div>').join("")||"<p>ابدأ المحادثة.</p>"}el.querySelector("form").onsubmit=async e=>{e.preventDefault();let f=e.target.querySelector("textarea"),body=f.value.trim();if(!body)return;let r=await db.from("market_messages").insert({conversation_id:id,sender_id:user.id,body});if(r.error)return error(r.error);f.value="";await load()};await load()}
if(db){db.auth.getUser().then(r=>{user=r.data.user||null;change()});db.auth.onAuthStateChange((_e,session)=>{user=session?.user||null;change()})}
window.jandaliCloud={get user(){return user},setOnChange(fn){change=fn},listings,publish,account,mine,contact,chats,error,authModal};
})();
