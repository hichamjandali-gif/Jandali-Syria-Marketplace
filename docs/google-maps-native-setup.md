# إعداد Google Maps Native لتطبيق السوق العربي

هذه الخطوات مطلوبة مرة واحدة قبل اختبار خريطة Google على هاتف Android.

## 1. إعداد Google Cloud

1. افتح https://console.cloud.google.com/
2. أنشئ مشروعاً باسم `Jandali Arab Market Maps` أو اختر مشروعاً مخصصاً لهذا التطبيق.
3. اربط حساب Billing. لا تضع بيانات الدفع في المستودع أو في المحادثة.
4. من APIs & Services فعّل **Maps SDK for Android**.
5. أنشئ API key جديداً مخصصاً لتطبيق Android.

## 2. تقييد مفتاح Android

في إعدادات المفتاح:

- Application restriction: **Android apps**
- Package name: `com.jandali.arabmarket`
- SHA-1 certificate fingerprint (مفتاح Release الدائم):

```
5D:B5:AA:09:B1:8B:8E:F5:F9:8E:1E:C8:2C:E0:3C:F2:AE:8C:B2:00
```

- API restriction: **Maps SDK for Android** فقط.

لا تستخدم Debug SHA-1، ولا تضع المفتاح في HTML أو Dart أو ملف عام.

## 3. إضافة المفتاح إلى GitHub Actions

من مستودع GitHub:

1. Settings → Secrets and variables → Actions.
2. اختر New repository secret.
3. الاسم: `MAPS_API_KEY`
4. القيمة: مفتاح Google Maps المقيد الذي أنشأته.
5. احفظه.

Workflow يقرأ المفتاح من GitHub Secret ويضعه في Android Manifest أثناء البناء. إذا لم يكن السر موجوداً، قد ينجح التحليل والبناء بمفتاح placeholder، لكن خرائط Google لن تعرض البلاطات؛ لذلك لا تعتبر ذلك اختباراً ناجحاً.

## 4. ما الذي يستخدمه التطبيق؟

- Google Maps SDK for Android: عرض الخريطة الأصلية داخل Flutter.
- Geolocator: طلب GPS عند ضغط المستخدم على زر موقعي.
- Geocoding: تحويل الإحداثيات والعناوين إلى اسم مدينة ورمز بريدي عند توفرهما.
- Supabase: جلب الإعلانات وتخزين إحداثيات الإعلانات الجديدة.
- نطاق البحث: من 2 إلى 500 كم، مع دائرة على الخريطة وتغيير تقريب الكاميرا.

## 5. حدود يجب معرفتها

- GPS قد يحدد الإحداثيات دون إنترنت، لكن بلاطات Google Maps تحتاج اتصال إنترنت.
- اسم المدينة والرمز البريدي نتيجة خدمة الترميز الجغرافي وقد لا يتوفران أو يكونان دقيقين في كل نقطة؛ راجع العنوان قبل التأكيد.
- فلترة النطاق الحالية تعمل على الإعلانات التي لديها `lat/lng`. الإعلانات القديمة التي لا تحتوي إحداثيات لن تظهر ضمن نتائج النطاق حتى يتم تحديث موقعها.
- لم يتم إصدار APK جديد أو دمج هذا الفرع في `main`.
