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
function authModal(){const el=modal('<h2>حسابي في سوق هشام جندالي</h2><p>سجّل بالبريد الإلكتروني لتتمكن من نشر إعلان ومراسلة البائعين.</p><form id="market-auth-form"><input name="email" type="email" autocomplete="email" placeholder="البريد الإلكتروني" required><input name="password" type="password" minlength="6" autocomplete="current-password" placeholder="كلمة المرور (6 أحرف على الأقل)" required><button class="primary" name="mode" value="login">تسجيل الدخول</button><button name="mode" value="signup">إنشاء حساب جديد</button></form><p>قد تحتاج إلى تأكيد البريد الإلكتروني من الرسالة المرسلة إليك.</p>');el.querySelector("form").onsubmit=async e=>{e.preventDefault();const btn=e.submitter;btn.disabled=true;const f=new FormData(e.target),email=f.get("email"),password=f.get("password");try{const r=btn.value==="signup"?await db.auth.signUp({email,password}):await db.auth.signInWithPassword({email,password});if(r.error)throw r.error;if(btn.value==="signup"&&!r.data.session)notify("أُرسل طلب إنشاء الحساب. افتح بريدك لتأكيده ثم سجّل الدخول.");else{el.remove();notify("تم تسجيل الدخول")}}catch(err){error(err)}finally{btn.disabled=false}}}
async function account(){if(!db)return error("الاتصال بالسوق غير متاح");if(!user)return authModal();const el=modal('<h2>حسابي</h2><p>البريد: <b>'+safe(user.email)+'</b></p><p>هذا حساب حقيقي. لا توجد شارة توثيق ما لم يتم التحقق فعلاً.</p><button id="market-mine" class="primary">إعلاناتي المنشورة</button><button id="market-chats">الرسائل الخاصة</button><button id="market-signout">تسجيل الخروج</button>');el.querySelector("#market-signout").onclick=async()=>{let r=await db.auth.signOut();if(r.error)return error(r.error);el.remove()};el.querySelector("#market-mine").onclick=mine;el.querySelector("#market-chats").onclick=chats}
function toUI(x){const photos=Array.isArray(x.photo_urls)?x.photo_urls.filter(url=>typeof url==="string"&&url.trim()):[];return {id:x.id,listingId:x.id,cloud:true,ownerId:x.owner_id,categoryId:x.category,title:x.title,price:x.price==null?"حسب الاتفاق":x.price+" "+(x.currency==="USD"?"$":"ل.س"),priceNum:Number(x.price)||0,city:x.city+(x.district?" - "+x.district:""),lat:x.lat==null?null:Number(x.lat),lng:x.lng==null?null:Number(x.lng),emoji:"📦",bg:"#F6F5F1",desc:x.description,date:"الآن",seller:"مستخدم السوق",phone:x.contact_phone||"",isFree:x.price===0,images:photos,localOwner:!!user&&x.owner_id===user.id,status:x.status}}

function getConfirmedSearchArea(){try{const p=JSON.parse(localStorage.getItem("jandali-confirmed-search-location-v1")||"null");if(!p||p.lat==null||p.lon==null||p.lat===""||p.lon==="")return null;const lat=Number(p.lat),lon=Number(p.lon);if(!Number.isFinite(lat)||!Number.isFinite(lon)||Math.abs(lat)>90||Math.abs(lon)>180)return null;const radius=Number(p.radiusKm);return {lat,lon,radiusKm:Number.isFinite(radius)&&radius>0?Math.min(50,Math.max(1,radius)):25};}catch(_){return null}}
function distanceKm(aLat,aLon,bLat,bLon){const rad=v=>v*Math.PI/180,dLat=rad(bLat-aLat),dLon=rad(bLon-aLon),x=Math.sin(dLat/2)**2+Math.cos(rad(aLat))*Math.cos(rad(bLat))*Math.sin(dLon/2)**2;return 6371*2*Math.atan2(Math.sqrt(x),Math.sqrt(1-x));}
function isInsideConfirmedArea(ad,area){if(!area)return true;if(ad.lat==null||ad.lng==null||ad.lat===""||ad.lng==="")return false;const lat=Number(ad.lat),lng=Number(ad.lng);if(!Number.isFinite(lat)||!Number.isFinite(lng)||Math.abs(lat)>90||Math.abs(lng)>180)return false;return distanceKm(area.lat,area.lon,lat,lng)<=area.radiusKm+0.001;}
function listingCoordinates(ad){const geo=window.__JANDALI_GEO__||{},city=String(ad.city||"").trim();const candidates=[city,city.split(" - ")[0].trim(),city.split("،")[0].trim()];for(const key of candidates){const point=geo[key];if(Array.isArray(point)&&Number.isFinite(Number(point[0]))&&Number.isFinite(Number(point[1])))return {lat:Number(point[0]),lng:Number(point[1])};}const key=Object.keys(geo).find(k=>city.startsWith(k+" - ")||city.startsWith(k+"،"));const point=key?geo[key]:null;if(Array.isArray(point)&&Number.isFinite(Number(point[0]))&&Number.isFinite(Number(point[1])))return {lat:Number(point[0]),lng:Number(point[1])};return null;}

/* Public TEST fixtures: read-only client-side examples; never inserted into Supabase. */
function testImage(symbol,label,bg,accent){
 const svg='<svg xmlns="http://www.w3.org/2000/svg" width="800" height="600" viewBox="0 0 800 600"><rect width="800" height="600" rx="36" fill="'+bg+'"/><circle cx="400" cy="250" r="170" fill="'+accent+'" opacity=".13"/><circle cx="400" cy="250" r="132" fill="'+accent+'" opacity=".18"/><text x="400" y="300" text-anchor="middle" font-size="190" font-family="Arial,sans-serif">'+symbol+'</text><rect x="220" y="430" width="360" height="68" rx="34" fill="'+accent+'"/><text x="400" y="476" text-anchor="middle" font-size="34" font-weight="700" fill="#fff" font-family="Arial,sans-serif">TEST • '+label+'</text></svg>';
 return "data:image/svg+xml;charset=UTF-8,"+encodeURIComponent(svg);
}
const TEST_ADS=[
 {id:"jandali-test-car-bmw",categoryId:"cars",title:"TEST - سيارة BMW",price:"1,234,567 ل.س (سعر تجريبي)",priceNum:1234567,city:"دمشق - المزة",district:"المزة",emoji:"🚗",bg:"#E3F2FD",desc:"إعلان تجريبي للاختبار فقط، لا تتصل. سيارة BMW تجريبية لا تمثل عرض بيع حقيقياً.",date:"TEST",seller:"TEST",phone:"0999999999",isFree:false,localOwner:false,status:"active",cloud:false,test:true,imageSymbol:"🚗",imageLabel:"BMW",imageAccent:"#1565C0"},
 {id:"jandali-test-house",categoryId:"houses",title:"TEST - شقة للإيجار",price:"999,999 ل.س (سعر تجريبي)",priceNum:999999,city:"ريف دمشق - جرمانا",district:"جرمانا",emoji:"🏠",bg:"#E8F5E9",desc:"إعلان تجريبي للاختبار فقط، لا تتصل. شقة تجريبية في جرمانا.",date:"TEST",seller:"TEST",phone:"0999999999",isFree:false,localOwner:false,status:"active",cloud:false,test:true,imageSymbol:"🏠",imageLabel:"شقة",imageAccent:"#2E7D32"},
 {id:"jandali-test-free-chair",categoryId:"free",title:"TEST - كرسي مجاناً",price:"مجاناً (TEST)",priceNum:0,city:"حلب - سيف الدولة",district:"سيف الدولة",emoji:"🪑",bg:"#FFF3E0",desc:"إعلان تجريبي للاختبار فقط، لا تتصل. كرسي تجريبي مجاني للاختبار.",date:"TEST",seller:"TEST",phone:"0999999999",isFree:true,localOwner:false,status:"active",cloud:false,test:true,imageSymbol:"🪑",imageLabel:"كرسي مجاني",imageAccent:"#EF6C00"},
 {id:"jandali-test-driver-job",categoryId:"jobs",title:"TEST - مطلوب سائق",price:"راتب 999,999 ل.س (TEST)",priceNum:999999,city:"حمص - الوعر",district:"الوعر",emoji:"🚚",bg:"#EDE7F6",desc:"إعلان تجريبي للاختبار فقط، لا تتصل. وظيفة سائق وهمية لا يوجد توظيف حقيقي.",date:"TEST",seller:"TEST",phone:"0999999999",isFree:false,localOwner:false,status:"active",cloud:false,test:true,imageSymbol:"🚚",imageLabel:"وظيفة سائق",imageAccent:"#6A1B9A"},
 {id:"jandali-test-jacket",categoryId:"clothes",title:"TEST - جاكيت",price:"123,456 ل.س (سعر تجريبي)",priceNum:123456,city:"حماة - القصور",district:"القصور",emoji:"🧥",bg:"#FCE4EC",desc:"إعلان تجريبي للاختبار فقط، لا تتصل. جاكيت للعرض التجريبي فقط.",date:"TEST",seller:"TEST",phone:"0999999999",isFree:false,localOwner:false,status:"active",cloud:false,test:true,imageSymbol:"🧥",imageLabel:"جاكيت",imageAccent:"#AD1457"},
 {id:"jandali-test-samsung",categoryId:"phones",title:"TEST - موبايل سامسونج",price:"234,567 ل.س (سعر تجريبي)",priceNum:234567,city:"اللاذقية - الزراعة",district:"الزراعة",emoji:"📱",bg:"#F3E5F5",desc:"إعلان تجريبي للاختبار فقط، لا تتصل. هاتف سامسونج تجريبي.",date:"TEST",seller:"TEST",phone:"0999999999",isFree:false,localOwner:false,status:"active",cloud:false,test:true,imageSymbol:"📱",imageLabel:"سامسونج",imageAccent:"#4527A0"},
 {id:"jandali-test-cat",categoryId:"animals",title:"TEST - قطة",price:"55,555 ل.س (سعر تجريبي)",priceNum:55555,city:"طرطوس - الكرامة",district:"الكرامة",emoji:"🐈",bg:"#FFF8E1",desc:"إعلان تجريبي للاختبار فقط، لا تتصل. صورة قطة تجريبية، لا يوجد حيوان للبيع.",date:"TEST",seller:"TEST",phone:"0999999999",isFree:false,localOwner:false,status:"active",cloud:false,test:true,imageSymbol:"🐈",imageLabel:"قطة",imageAccent:"#F9A825"},
 {id:"jandali-test-plumber",categoryId:"services",title:"TEST - سباك",price:"99,999 ل.س (سعر تجريبي)",priceNum:99999,city:"إدلب - القصور",district:"القصور",emoji:"🔧",bg:"#EFEBE9",desc:"إعلان تجريبي للاختبار فقط، لا تتصل. خدمة سباكة افتراضية للاختبار.",date:"TEST",seller:"TEST",phone:"0999999999",isFree:false,localOwner:false,status:"active",cloud:false,test:true,imageSymbol:"🔧",imageLabel:"سباك",imageAccent:"#5D4037"},
 {id:"jandali-test-table",categoryId:"furniture",title:"TEST - طاولة",price:"111,111 ل.س (سعر تجريبي)",priceNum:111111,city:"درعا - البلد",district:"البلد",emoji:"🪑",bg:"#E0F2F1",desc:"إعلان تجريبي للاختبار فقط، لا تتصل. طاولة منزلية تجريبية.",date:"TEST",seller:"TEST",phone:"0999999999",isFree:false,localOwner:false,status:"active",cloud:false,test:true,imageSymbol:"🪑",imageLabel:"طاولة",imageAccent:"#00796B"},
 {id:"jandali-test-motorbike",categoryId:"bikes",title:"TEST - دراجة نارية",price:"333,333 ل.س (سعر تجريبي)",priceNum:333333,city:"الرقة - المشلب",district:"المشلب",emoji:"🏍️",bg:"#E8EAF6",desc:"إعلان تجريبي للاختبار فقط، لا تتصل. دراجة نارية تجريبية فقط.",date:"TEST",seller:"TEST",phone:"0999999999",isFree:false,localOwner:false,status:"active",cloud:false,test:true,imageSymbol:"🏍️",imageLabel:"دراجة نارية",imageAccent:"#283593"},
 {id:"jandali-test-coffee-machine",categoryId:"kitchen",title:"TEST - مكنة قهوة",price:"77,777 ل.س (سعر تجريبي)",priceNum:77777,city:"دير الزور - القصور",district:"القصور",emoji:"☕",bg:"#FFFDE7",desc:"إعلان تجريبي للاختبار فقط، لا تتصل. ماكينة قهوة تجريبية.",date:"TEST",seller:"TEST",phone:"0999999999",isFree:false,localOwner:false,status:"active",cloud:false,test:true,imageSymbol:"☕",imageLabel:"مكنة قهوة",imageAccent:"#6D4C41"}
].map(ad=>({...ad,images:[testImage(ad.imageSymbol,ad.imageLabel,ad.bg,ad.imageAccent)]}));

async function listings(){if(!db)throw Error("تعذر تحميل اتصال Supabase");const area=getConfirmedSearchArea();let query=db.from("market_listings").select("*").eq("status","active").order("created_at",{ascending:false});if(area){const latPad=area.radiusKm/111.045,cos=Math.max(0.01,Math.cos(area.lat*Math.PI/180)),lonPad=area.radiusKm/(111.045*cos);query=query.gte("lat",Math.max(-90,area.lat-latPad)).lte("lat",Math.min(90,area.lat+latPad)).gte("lng",Math.max(-180,area.lon-lonPad)).lte("lng",Math.min(180,area.lon+lonPad));}const r=await query.limit(1000);if(r.error)throw r.error;return [...(r.data||[]).map(toUI),...TEST_ADS].filter(ad=>isInsideConfirmedArea(ad,area))}
async function publish(ad){
 if(!db)throw Error("تعذر تحميل اتصال Supabase");
 if(!user){authModal();throw Error("سجّل الدخول أولاً، ثم انشر إعلانك")}
 const coords=listingCoordinates(ad);
 if(!coords)throw Error("اختر المدينة من تحديد الموقع أولاً حتى نحفظ إحداثيات الإعلان ويظهر ضمن دائرة البحث.");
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
 const row={id:listingId,owner_id:user.id,title:ad.title,description:ad.desc||ad.title,category:ad.categoryId,city:ad.city,lat:coords.lat,lng:coords.lng,contact_phone:ad.phone||null,district:ad.district||null,price:ad.isFree?0:(ad.priceNum||null),currency:ad.price?.includes("$")?"USD":"SYP",photo_urls:urls};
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
window.jandaliCloud={get user(){return user},setOnChange(fn){change=fn},refresh(){change()},listings,publish,account,mine,contact,chats,error,authModal};
})();
