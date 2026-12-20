# سيرفر Better MC [FORGE] BMC4 على GitHub

سيرفر ماين كرافت 1.20.1 (Forge) بباك Better MC [FORGE] BMC4، بيشتغل على GitHub Actions.
مفيش حاجة بتشتغل على جهازك.

## التشغيل

1. ادخل على الريبو: `Actions` → `Better MC BMC4 Server` → `Run workflow`.
2. استنى لين ما الـ job اللي اسمه `server` يوصل لخطوة `Start tunnel`.
3. افتح الخطوة `Start tunnel` واقرأ العنوان (بيظهر كمان في ملخص التشغيل):
   - من غير أي إعدادات: عنوان مؤقت من `bore.pub` شكله `bore.pub:12345`.
   - لو ضفت `PLAYIT_SECRET` (تحت): العنوان الثابت اللي في لوحة playit.gg.

اللاعبين لازم يكونوا مركّبين نفس إصدار الباك: **Better MC [FORGE] 1.20.1 v66** من CurseForge
(Forge 47.x، ماين كرافت 1.20.1، Java 17). بعدين: Multiplayer → Add Server → العنوان.

## مدة التشغيل

- كل تشغيلة بتقعد حوالي **5 ساعات و20 دقيقة**، وبعدها السيرفر يقف لوحده ويحفظ العالم.
- GitHub بيقفل الـ job بعد 6 ساعات كحد أقصى، فالإيقاف بيحصل قبلها.
- العالم بيتحفظ كـ artifact اسمه `world-backup` (مدة 30 يوم) وبيرجع تلقائيًا في التشغيلة الجاية.
- الريبو لازم يكون **Public** عشان دقائق Actions تبقى مجانية. الـ Private فيه 2000 دقيقة في الشهر.

## إعدادات اختيارية

كلها من `Settings` → `Secrets and variables` → `Actions` → `Variables`:

| الاسم | القيمة الافتراضية | المعنى |
| --- | --- | --- |
| `MEMORY` | `6G` | الرام المخصصة للسيرفر |
| `MAX_PLAYERS` | `10` | أقصى عدد لاعبين |
| `ONLINE_MODE` | `true` | `false` يسمح بحسابات غير أصلية (كراك) |
| `MOTD` | `Better MC [FORGE] BMC4` | الاسم في قائمة السيرفرات |
| `SERVER_PORT` | `25565` | بورت السيرفر الداخلي |
| `SERVER_PACK_FILE_ID` | `10404009` | رقم ملف Server Pack في CurseForge (v66) |

## عنوان ثابت مع playit.gg (اختياري)

1. اعمل حساب على https://playit.gg ثم أضف Agent من الداشبورد وانسخ الـ Secret Key.
2. في playit.gg: أضف Tunnel نوعه **Minecraft Java**، Local Address `127.0.0.1`، Local Port `25565`.
3. في الريبو: `Settings` → `Secrets and variables` → `Actions` → `Secrets` → New secret
   باسم `PLAYIT_SECRET` وحط فيه المفتاح.
4. شغّل الـ workflow. العنوان الثابت هو اللي ظهر لك في playit.gg.

## ملاحظات

- Stores الرام والملفات مش دائمة: أي حاجة بره مجلدات العالم (`world*`) بتضيع بعد كل تشغيلة.
- أي حد معاه العنوان يقدر يدخل السيرفر طالما `ONLINE_MODE=true` (لازم حساب ماين كرافت أصلي).
- السيرفر بيستخدم آخر Server Pack نزل من CurseForge لـ BMC4.
