# FREE GHOST X v2 — Flutter + baksmali

## الميزات
- استيراد APK محلياً واستخراج كل ملفات `classes*.dex`.
- تحليل ساكن أولي لمراجع النصوص واستدعاءات الدوال.
- عرض قائمة الأصناف والدوال لكل DEX.
- تفكيك الصنف المحدد إلى Smali باستخدام baksmali/dexlib2 الأصليتين على Android.
- البحث في المؤشرات وتصدير تقارير TXT وJSON وHTML.

## البناء
يتطلب Flutter stable وAndroid SDK/NDK حسب متطلبات Flutter، وJDK 17.
محلياً:
1. `flutter create --platforms=android --org com.freeghostx --project-name free_ghost_x --android-language kotlin .`
2. `bash tool/restore_main_activity.sh`
3. `flutter pub get`
4. `flutter analyze`
5. `flutter build apk --release`

GitHub Actions ينفذ الخطوات نفسها ويرفع `app-release.apk` كـ Artifact عند نجاح البناء.

## حدود التحليل
- فحص الشراء/الاشتراك استدلالي. وجود كلمة أو مكتبة Billing وحدها لا يثبت مسار شراء فعّالاً أو تحقق الاستحقاق.
- الدرجات ترتيب أدلة وليست احتمالات إحصائية.
- التفكيك يعتمد على dexlib2/baksmali؛ ملفات DEX المشفرة أو المحمية خارج نطاقه.
- التطبيق لا يشغّل APK المفحوص ولا يتجاوز التوقيع أو الحماية.
