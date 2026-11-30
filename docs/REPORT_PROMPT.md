# Offline Transfer — PDF hisobot uchun prompt

Quyidagi matnni to‘liq nusxalab, Claude Code'ga (shu loyiha papkasida) bering.

---

Sen "Offline Transfer" Flutter loyihasi (`c:\Users\latipov_coder\Desktop\offline transfer`) bo‘yicha
**o‘zbek tilida, professional PDF hisobot** tayyorlaysan. Hisobot fayli: `docs/Offline_Transfer_Hisobot.pdf`.
Kodni o‘qib, quyidagi faktlarni tekshir va yangila; o‘lchanmagan raqamni hech qachon o‘lchangan deb yozma —
har bir raqam yonida **"O‘lchangan"**, **"Hisoblangan"** yoki **"Taxmin"** belgisi bo‘lsin.

## 0. Avval qilinadigan o‘lchovlar
1. Telefon (Galaxy A71, seriya `RZ8NB05C3KX`) ulangan bo‘lsa: `android/app/src/androidTest/` ichida
   `DeviceBenchmarkTest` yoz (runner va bog‘liqliklar `android/app/build.gradle.kts` ga qo‘shilgan).
   Telefonda o‘lcha: AES-256-GCM (1 MiB yozuvlar), SHA-256, diskka yozish+fsync, o‘qish va to‘liq zanjir:
   yuboruvchi thread → 1 MiB OS pipe → qabul qiluvchi thread → part fayl (512 MiB). Shuningdek
   uzilishdan keyin davom ettirish (resume) va buzilgan yozuvni rad etishni ham tekshir. Natijani
   `adb logcat -s OTBENCH` dan ol. Debug APK'ni `am instrument` bilan ishga tushir (connectedAndroidTest
   ilovani o‘chirib yuboradi), oxirida release APK'ni qayta o‘rnat.
2. Ikki telefon: foydalanuvchi v1.2.0 da ikki telefon o‘rtasida uzatish ishlashini tasdiqlagan.
   MB/s hali o‘lchanmagan — foydalanuvchidan fayl hajmi va ketgan vaqtni so‘ra (masalan "1 GB — 45 s"),
   yoki ikkala telefon USB orqali ulangan bo‘lsa 100 MB / 1 GB / 4 GB ni Wi-Fi yoqilgan va o‘chirilgan
   holatda o‘lcha. Ma’lumot bo‘lmasa, bu raqamlarni "Kutilmoqda" deb belgila.

## 1. Hisobot tuzilishi
1. Muqova: ilova ikonkasi (`assets/images/app_logo.png`), nom, versiya 1.2.1 (build 4), sana, "Muallif: Latipov".
2. Qisqa xulosa: nima qilindi va asosiy raqamlar (1 sahifa).
3. Arxitektura diagrammasi: Flutter UI → Dart `TransferService` (boshqaruv protokoli, HMAC-SHA256)
   → Kotlin `TransferEngine` (Nearby STREAM payload) → `SecureStream` (AES-256-GCM, SHA-256, checkpoint).
4. Protokol v3 ketma-ketligi: hello → batch → transferInit → transferResume(offset) → oqim →
   complete(SHA-256) → verified; pause/resume/cancel/error/progress xabarlari.
5. **Chunk/yozuv formati** (jadval bilan):
   - Yozuv hajmi: 1 MiB (1 048 576 bayt) ochiq ma’lumot.
   - Har bir yozuvga qo‘shimcha: 4 bayt uzunlik + 16 bayt GCM tegi = 20 bayt (≈0,0019%).
   - Sarlavha: "OTS3" + tid + offset + hajm + 8 baytli nonce + yozuv hajmi (UUID tid uchun 69 bayt).
   - IV = nonce(8) + yozuv raqami(4); AAD = tid + yozuv raqami + fayl hajmi.
   - Kalit: QR orqali 256-bit sessiya kaliti → HMAC-SHA256 bilan alohida oqim kaliti.
   - Checkpoint: har 64 MiB da fsync; uzilishda oxirgi to‘liq yozuvgacha saqlanadi (odatda ≤1 MiB yo‘qotish,
     jarayon to‘satdan o‘lsa ≤64 MiB). Qabul qiluvchida 8 MiB gacha oldindan o‘qish (read-ahead) thread’i bor.
   - Boshqaruv xabarlari ≤32 KB (Nearby BYTES chegarasi), progress UI'ga 200 ms da, ack 1 s da.
   - Taymautlar: javob 30 s, hello 20 s, "stall" 45 s, tasdiq 3 daq; QR 5 daqiqa amal qiladi (4 da yangilanadi).
6. **Hajm misollari** (jadval, "Hisoblangan"): 100 MB, 1 GB, 4 GB, 10 GB, 50 GB uchun — yozuvlar soni,
   checkpointlar soni, qo‘shimcha baytlar, uzilganda qayta yuboriladigan maksimal hajm.
   Nazariy chegara: yozuv indeksi 32-bit → 4 PiB; amalda faqat xotira bilan cheklangan
   (bo‘sh joy oldindan tekshiriladi, 32 MiB zaxira bilan).
7. **Tezlik** (grafik + jadval):
   - O‘lchangan, kompyuter: eski Dart AES-GCM ≈ **1,14 MB/s**; yangi native kodek (desktop JVM)
     shifrlash+hash ≈ **83 MB/s**, ochish+hash+yozish ≈ **81 MB/s**.
   - O‘lchangan, telefon: 0-bosqich natijalari (Snapdragon 730).
   - Radio: Wi-Fi Direct / Bluetooth tezligi — ikki telefonda o‘lchanmaguncha "Taxmin" deb yoz
     (Wi-Fi Direct odatda 10–40 MB/s, Bluetooth ~0,1–0,3 MB/s).
   - Vaqt misollari ("Hisoblangan"): 1 GB / 4 GB / 10 GB fayl 10, 20, 30 MB/s da necha daqiqa.
8. Xavfsizlik: AES-256-GCM, HMAC-SHA256, SHA-256 yakuniy tekshiruv, hello orqali yuboruvchini tasdiqlash,
   fayl nomini tozalash, QR muddati.
9. Ishonchlilik: resume, stall aniqlash, bo‘sh joy tekshiruvi, foreground service + Wi-Fi lock,
   xatolar kod sifatida uzatiladi (har telefon o‘z tilida ko‘rsatadi).
10. UI: iOS uslubidagi glass dizayn, optimizatsiya qoidalari (statik aurora, soxta-shisha kartalar,
    blur faqat kerakli joyda), intro animatsiyasi, 3 til (o‘zbek, rus, ingliz), skrinshotlar:
    `build/report/shots/` (haqiqiy telefon) va `build/ui-preview/` (testlardan; yo‘q bo‘lsa `flutter test` bilan qayta yarat).
11. Testlar: 75 ta Dart testi (protokol, avtomatik qayta urinish/resume, tarjima, 3 tilda × 4 ekran
    o‘lchami UI), 15 ta Kotlin testi (kodek va read-ahead). Haqiqiy telefonda tekshirilganlar (Galaxy A71, Android 13): o‘rnatish, intro, Nearby advertising
    ishga tushdi, ruxsat oynasi, tizim fayl tanlagichi 300 MB faylni nusxalamasdan ~0,46 s da qaytardi,
    kamera ochildi, tilni jonli almashtirish.
12. Ikki telefon sinovida topilgan xato va tuzatish (alohida bo‘lim): har bir oqim "failed after 0 of
    -1 bytes" bilan uzilardi, chunki yuboruvchi pipe’ning o‘qish tomonini sendPayload() dan keyin
    yopib qo‘yardi, Nearby esa shu deskriptordan o‘qishda davom etadi. Endi u faqat Nearby oqimni
    rad etganda yopiladi. Shu bilan birga qo‘shildi: avtomatik qayta urinish (fayl uchun 4 tagacha
    urinish, har biri checkpoint’dan davom etadi, qabul qiluvchi 60 s kutadi), abort’da checkpoint
    saqlanishi, logcat’da `OTEngine` diagnostikasi va xato oynasida "Texnik ma’lumot".
13. Release: v1.2.1 (build 4), universal APK (arm64-v8a, armeabi-v7a, x86_64), ~69 MB,
    git tegi `v1.2.1`. Telefonlar Wi-Fi holatini bir-biriga yuboradi; Bluetooth’da qolsa ogohlantirish chiqadi.
14. Cheklovlar va keyingi qadamlar: haqiqiy MB/s o‘lchovlari, iOS yo‘q, ko‘p kichik fayllarda har fayl
    uchun boshqaruv aylanishi.

## 2. Texnik talablar
- HTML+CSS bilan yoz, so‘ng Microsoft Edge headless orqali PDF qil:
  `msedge --headless --print-to-pdf=docs/Offline_Transfer_Hisobot.pdf hisobot.html`.
- A4, toza tipografiya, rasmlar base64 bilan joylansin, grafiklar inline SVG.
- Tayyor PDF sahifalarini Read bilan ko‘rib chiq: matn sig‘ishi, rasmlar va raqamlar to‘g‘riligini tekshir.
