# تشغيل AniArabic API على Render

1. افتح https://dashboard.render.com/blueprints
2. اختر New Blueprint واربط GitHub.
3. اختر مستودع lbza5/AniArabic-iOS.
4. سيقرأ Render ملف render.yaml ويعرض خدمة ani-arabic-api.
5. وافق على النشر واختر الخطة المجانية إذا كانت متاحة.
6. انتظر حتى تصبح الخدمة Live.
7. تحقق من https://YOUR-SERVICE.onrender.com/health — يجب أن تعرض status: ok.
8. على iPhone: AniArabic > Settings > API URL ثم أدخل https://YOUR-SERVICE.onrender.com واحفظ.
9. جرّب البحث.

ملاحظات:
- لا تستعمل 127.0.0.1 لأنه يشير إلى جهاز iPhone نفسه.
- حساب Render مطلوب وقد يخضع لقيود الخطة أو النوم أثناء عدم الاستخدام.
- صحة /health لا تضمن أن كل مصادر الأنمي تعمل؛ يجب اختبار البحث والحلقات والتشغيل.
- قد تفشل بعض الروابط في AVPlayer إن كانت تحتاج headers أو صيغة غير مدعومة.
- استعمل المصادر والمحتوى حسب الحقوق والشروط المعمول بها.
