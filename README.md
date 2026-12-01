# طوكيو نيون — مشروع iOS

اللعبة كاملة جوه التطبيق وبتشتغل من غير نت (الموديلات والخطوط والمكتبات كلها جوه فولدر `Game`).

## الطريقة 1: من غير ماك (GitHub Actions)
1. اعمل حساب على github.com واعمل Repository جديد (Private عادي).
2. ارفع كل محتويات الفولدر ده عليه (Upload files، أو `git push`). لازم فولدر `.github` يترفع كمان.
3. ادخل على تبويب **Actions** ← **Build IPA** ← **Run workflow**.
4. بعد حوالي 5 دقايق، افتح الـ run وهتلاقي تحت **Artifacts** ملف `TokyoNeon-ipa`. نزّله وفكّه، جواه `TokyoNeon-unsigned.ipa`.
5. الملف ده **مش موقّع**. عشان تنزله على الآيفون، استخدم برنامج بيوقّعه بحساب Apple ID بتاعك:
   - **Sideloadly** أو **AltStore** (على ويندوز أو ماك): افتح البرنامج، اختار الـ ipa، ودخّل الـ Apple ID.
   - بعد التنزيل: الإعدادات ← عام ← VPN وإدارة الأجهزة ← اعمل Trust للحساب بتاعك.
   - بحساب Apple مجاني التطبيق بيشتغل 7 أيام وبعدين تعيد توقيعه.

## الطريقة 2: على ماك فيه Xcode
```
brew install xcodegen
cd TokyoNeon
xcodegen generate
open TokyoNeon.xcodeproj
```
في Xcode: اختار الـ Target ← Signing & Capabilities ← اختار الـ Team بتاعك، وغيّر الـ Bundle Identifier لو لزم. وصّل الآيفون واضغط Run.
عشان تطلّع ipa: Product ← Archive ← Distribute App.

## ملاحظات
- التطبيق بيفتح بالعرض (Landscape) وفيه أزرار لمس.
- الجودة الافتراضية على الموبايل "متوسطة"، تقدر تغيّرها من الإعدادات جوه اللعبة.
- حقوق الموديلات في `CREDITS.md` وجوه اللعبة في "حقوق الموديلات".
