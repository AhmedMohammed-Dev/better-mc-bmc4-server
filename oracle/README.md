# تشغيل السيرفر على Oracle Cloud Always Free (بنج أقل ~60ms)

ده البديل الأسرع من GitHub + playit. السيرفر بيشتغل على جهاز مجاني للأبد في أوروبا
(ميلان أو مرسيليا = 55-65ms من مصر)، بعنوان IP ثابت، من غير tunnel ومن غير إعادة تشغيل كل 5 ساعات.

## اللي هتعمله أنت (مرة واحدة)

1. اعمل حساب على https://signup.cloud.oracle.com
   - **Home Region:** اختار **Italy Northwest (Milan)** أو **France South (Marseille)** (الاتنين ~55ms من مصر).
     المنطقة دي مش بتتغير بعد كده، والجهاز المجاني لازم يكون فيها.
   - محتاج كارت بنك حقيقي (مش ميزة ولا كارت افتراضي) ورقم موبايل. بيتخصم ~1 دولار مؤقت ويرجع.
2. بعد ما الحساب يتفعل، من القائمة: **Compute → Instances → Create instance**
   - **Image:** Canonical Ubuntu **24.04** (أو 22.04)
   - **Shape:** Ampere **VM.Standard.A1.Flex**، **2 OCPU** و **12 GB** رام (ده كله الـ Always Free)
   - **Add SSH keys:** اختار Paste public key وحط المفتاح اللي في آخر الرسالة دي
   - سيب الباقي زي ما هو واضح واضغط **Create**
   - لو ظهر "Out of host capacity": غيّر Availability Domain أو جرب تاني بعد شوية (شائع في المجاني).
3. افتح البورت للسيرفر:
   **Networking → VCNs → اسم الـ VCN → Security Lists → Default Security List → Add Ingress Rules**
   - Source CIDR: `0.0.0.0/0`
   - IP Protocol: `TCP`
   - Destination Port Range: `25565`
   - Add Ingress Rules
4. ابعتلي **Public IP** بتاع الجهاز.

## اللي هعمله أنا بعد كده

- أدخل على الجهاز بالـ SSH من جهازك وأشغّل `oracle/setup.sh`:
  بينزّل سيرفر باك Better MC BMC4 v31.5، ويظبط `eula.txt` و`server.properties` و`variables.txt`
  (8 جيجا رام + G1GC)، ويعمله service في systemd بيقوم لوحده مع الجهاز، ونسخة احتياطية يومية للعالم،
  ويفتح البورت في firewall الجهاز.
- أتابع أول تشغيل (بينزّل GraalVM 21 والـ 320 مود وForge، حوالي 5-15 دقيقة) لحد ما السيرفر يرد.
- العنوان النهائي: `<Public IP>:25565` — اللاعبين يدخلوا بنفس الباك **v31.5** (Forge 47.3.7).

## ملاحظات

- الجهاز المجاني: 2 أنوية ARM + 12 جيجا رام + 200 جيجا تخزين + 10 تيرا ترافيك شهريًا.
- Oracle ممكن تسحب الجهاز لو فضل تحت 20% استخدام لمدة 7 أيام (السيرفر شغال عليه دائمًا فغالبًا مش مشكلة).
- سيبنا GitHub + playit زي ما هو شغال لحد ما Oracle يشتغل تمامًا، وبعدين نوقف التشغيل المستمر على GitHub.
- المفتاح الخاص `oracle_keys/oracle_mc` موجود على جهازك بره الريبو. مترفعوش على أي مكان.

## مفتاح SSH العام (للـ Paste في Oracle)

```
ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKYG+S0E1fmKTWDdOyxUXcMZr2WV66kbdkKoJ4/nEOoS bmc4-oracle
```
