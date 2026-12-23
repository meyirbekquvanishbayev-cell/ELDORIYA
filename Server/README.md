# Eldoria 0.9 · Yopiq xonalar serveri

Bitta server bir nechta mustaqil xona yuritadi. Har xonaga 8 kishigacha kira oladi. Jangni, zararni, topshiriqlarni, o‘lja va mukofotni server hisoblaydi. Xonani ochgan o‘yinchi chiqsa, qolganlar jangni davom ettiradi.

## Linuxda sinash

1. Linux x86-64 arxivini och. `Eldoria.x86_64`, `Eldoria.pck` va `Server` jildini birga saqla.
2. `Eldoria_Linux` jildida terminal och. Ushbu buyruqlarni bajar.

```sh
chmod +x Eldoria.x86_64 Server/server.sh
./Server/server.sh
```

3. Terminalda **WS loopback 8443** ko‘ringach, shu kompyuterda o‘yinni alohida och. **Internet** bo‘limida `ws://127.0.0.1:8443` manzilini yoz. **Xona yaratish**ni bos. Sehrni tanlab o‘yinga kir.
4. **Jamoa → Taklifni nusxalash** orqali taklifni ol. Ikkinchi o‘yinchini shu Linux kompyuterida sinash uchun yangi terminalda quyidagi buyruq bilan boshqa saqlash jildidan foydalan.

```sh
XDG_DATA_HOME="$HOME/.local/share/eldoria-guest" ./Eldoria.x86_64
```

5. Mehmon sifatida **Internet → Taklifni qo‘yish → Kod bilan kirish**ni tanla. O‘yin oynalarini alohida yopish mumkin. Serverni tugatish uchun server terminalida Ctrl+C ni bos.

`127.0.0.1` har qurilmaning o‘zini bildiradi. Bu manzil telefondan kompyuterga olib bormaydi. Bitta Wi-Fi tarmog‘idagi telefonlar uchun asosiy menyuda **Wi-Fi orqali** rejimi ham bor.

## Turli tarmoqlardan ulanish

Alohida Linux serverida tashqaridan ochiladigan domen, shu domenga mos ishonchli TLS sertifikati va TCP port kerak. Misoldagi fayl yo‘llarini o‘zingdagi to‘liq yo‘llarga almashtir. Serverni oddiy foydalanuvchi sifatida ishga tushir. Sertifikat zanjiri va uning kaliti PEM formatida bo‘lsin.

```sh
export ELDORIA_PORT=8443
export ELDORIA_DATA="$HOME/.local/share/eldoria-private"
export ELDORIA_TLS_CERT=/etc/eldoria/fullchain.pem
export ELDORIA_TLS_KEY=/etc/eldoria/privkey.pem
./Server/server.sh
```

Terminalda **WSS 8443** chiqadi. O‘yinchilarga haqiqiy manzilni, masalan, `wss://oyin.example.org:8443` shaklida ber. Bu yerda `example.org` namuna uchun. TLS fayllari ko‘rsatilmaganda server faqat shu kompyuter ichidagi ulanishlarni qabul qiladi. Mavjud HTTPS proksi shu kompyuterda ishlasa, WebSocket ulanishini ichki `127.0.0.1:8443` manziliga yo‘naltirish mumkin. Foydalanuvchi o‘yinda baribir tashqi `wss://` manzilidan foydalanadi.

**Birinchi o‘yinchi** server manzilini kiritadi va **Xona yaratish**ni bosadi. **Jamoa** oynasida 12 belgili kod va uni manzili bilan nusxalash tugmasi bor. Taklifni faqat birga o‘ynaydigan do‘stlarga yubor. **Ikkinchi o‘yinchi** taklifni nusxalab, **Internet → Taklifni qo‘yish → Kod bilan kirish**ni bosadi. Manzil va kodni alohida yozish ham mumkin.

## Saqlash va cheklovlar

- Har xonada har bir qurilmaning o‘z qahramoni bor. Qurilma ichida server manziliga bog‘langan maxfiy identifikator saqlanadi. Qaytishda o‘sha qurilma, server manzili va xona kodi kerak. Taxallus boshqa qurilmadan eski qahramonni ochmaydi. Ilova ma’lumotlarini o‘chirsang, qahramonni qaytarish imkoni yo‘qolishi mumkin.
- `ELDORIA_DATA` papkasini doimiy diskda saqla. Bir papka uchun bir vaqtning o‘zida faqat bitta server jarayoni ishlasin. Zaxira nusxasiga barcha xona papkalari kirsin. Maxfiy TLS kalitini va saqlanmalarni tarqatma.
- Harakatsiz bo‘sh xona 5 daqiqadan so‘ng xotiradan chiqariladi. Xona kodi va saqlangan qahramonlar diskda qoladi. Server qayta ishga tushsa yoki xona xotiradan chiqsa, tugamagan jang boshidan boshlanadi. Yakunlangan jangning olinmagan mukofoti saqlanadi.
- Sinov nusxasi bir serverda 16 faol xona va diskda 256 xona bilan cheklangan. Bu yuklama sinovi natijasi emas. Kod orqali kirish ishonchli do‘stlar guruhi uchun mo‘ljallangan. Hisobni boshqa qurilmaga ko‘chirish va ochiq xonalar ro‘yxati yo‘q.
- **Xona topilmadi** chiqsa, taklif va server manzilini tekshir. **Xona to‘lgan** bo‘lsa, joy bo‘shashini kut. **Serverga ulanib bo‘lmadi** chiqsa, server holati, port, domen va sertifikatni tekshir.

## Manba kodidan ishga tushirish

Godot 4.8 bilan loyiha jildida avval `godot --headless --import`, keyin `sh Server/server.sh` buyrug‘ini bajar. Linux arxivida bu ish uchun kerakli o‘yin dasturi tayyor.

```sh
d=$(mktemp -d)
godot --headless -s tests/private_test.gd -- "$d"
godot --headless -s tests/private_controls.gd -- "$d"
```
