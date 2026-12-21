# سيرفر Better MC [FORGE] BMC4 على GitHub

سيرفر ماين كرافت 1.20.1 (Forge) بباك Better MC [FORGE] BMC4، بيشتغل بالكامل على GitHub Actions.
مفيش أي حاجة بتشتغل أو بتتحمل على جهازك.

## العنوان

**العنوان الثابت:** `stalling-textile.tun.ply.gg`

- السيرفر مربوط بـ **playit.gg** باسم agent `bmc4-github` وتunnel اسمه `Better MC BMC4`
  (https://playit.gg/account/tunnels). البورت الافتراضي 25565 مش محتاج تكتبه.
- اللاعبين يدخلوا بنفس الإصدار: **Better MC [FORGE] 1.20.1 v31.5** من CurseForge
  (ماين كرافت 1.20.1، Forge 47.3.7، Java 17). بعدين Multiplayer → Add Server → العنوان.

## التشغيل المستمر

- **بنج أقل (~60ms):** فيه طريقة تانية على Oracle Cloud Always Free (مجاني للأبد) في أوروبا —
  شوف [`oracle/README.md`](oracle/README.md).
- في schedule كل 5 ساعات بيدخل تشغيل جديد في الطابور، وأول ما التشغيل الحالي يخلص
  (بيقف لوحده بعد حوالي 5 ساعات و20 دقيقة) الجديد بيبدأ فورًا. يعني السيرفر شغال علطول
  ومعاه نفس عنوان playit الثابت، والفرق بين التشغيلين حوالي 6-8 دقايق بس.
- للتشغيل اليدوي: `Actions` → `Better MC BMC4 Server` → `Run workflow`.
  فيه خيار `fresh_world` لو عايز تبدأ عالم جديد من غير استرجاع آخر نسخة.
- للإيقاف: `Actions` → التشغيل الحالي → Cancel workflow. العالم بيتحفظ برضه.
- لو الـ schedule اتوقف: GitHub بيوقف الـ schedules في الريبو الـ Public بعد 60 يوم
  من غير أي نشاط في الريبو. أي commit أو تشغيل يدوي بيرجّعه.

## العالم والإمكانيات

- العالم بيتحفظ في artifact اسمه `world-backup` (لمدة 30 يوم) وبيرجع تلقائيًا في التشغيلة الجاية.
- أي حاجة بره مجلدات العالم (`world*`) زي إضافات جديدة بتضيع بعد كل تشغيلة.
- الريبو **Public** عشان دقائق Actions تبقى مجانية وغير محدودة.
- الجهاز اللي GitHub بيديه للسيرفر: **4 أنوية، 16 جيجا رام، 14 جيجا تخزين** (ده أكبر جهاز
  مجاني متاح؛ الأجهزة الأكبر محتاجة خطة GitHub Team مدفوعة).
- السيرفر بياخد 8 جيجا من الرام (`MEMORY`) مع إعدادات G1GC.

## الإعدادات والملفات

- `PLAYIT_SECRET` (Secret): مفتاح agent اللي اسمه `bmc4-github` في playit.gg.
  لو المسحته، السكربت بيرجع تلقائيًا لنفق Pinggy المجاني (عنوان بيتغير كل حوالي 60 دقيقة).
- من `Settings` → `Secrets and variables` → `Actions` → `Variables`:

| الاسم | الافتراضي | المعنى |
| --- | --- | --- |
| `MEMORY` | `8G` | الرام المخصصة للسيرفر |
| `MAX_PLAYERS` | `10` | أقصى عدد لاعبين |
| `ONLINE_MODE` | `true` | `false` يسمح بحسابات غير أصلية (كراك) |
| `MOTD` | `Better MC [FORGE] BMC4` | الاسم في قائمة السيرفرات |
| `SERVER_PORT` | `25565` | بورت السيرفر الداخلي |
| `SERVER_PACK_FILE_ID` | `5694119` | رقم ملف Server Pack في CurseForge (v31.5) |
| `PLAYIT_ADDRESS` | `stalling-textile.tun.ply.gg` | عنوان playit الثابت (يتغير بس لو غيّرت الدومين من playit) |

## ملاحظات

- العنوان عام: أي حد معاه العنوان يقدر يدخل، وطالما `ONLINE_MODE=true` لازم حساب ماين كرافت أصلي.
- آخر عنوان حالي بيتسجل كمان في الـ commit status اللي اسمه `mc-server-address`.
