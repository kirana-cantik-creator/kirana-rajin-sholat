# Kirana Rajin Sholat (Versi 06)

Aplikasi pendamping ibadah: jadwal sholat wajib dan sunnah, alarm adzan, checklist harian, dzikir, hadis, catatan.

## Cara jadi APK
1. Buat repo baru di GitHub, unggah seluruh isi folder ini (branch `main`).
2. Buka tab **Actions**, jalankan **Build APK** (otomatis jalan saat push).
3. Setelah hijau, unduh **kirana-rajin-sholat-apk** di bagian Artifacts, lalu pasang `app-release.apk` di HP.

## Cara kerja
- Tampilan ada di `assets/index.html` (WebView). Alarm dijadwalkan secara native di `lib/main.dart`
  (30 hari ke depan, exact alarm, pulih setelah HP restart). Buka aplikasi minimal sebulan sekali.
- Pengaturan kota dan alarm dari tampilan disinkronkan lewat `KiranaBridge`.

## Agar alarm andal
Izinkan notifikasi dan "Alarm & pengingat", lalu matikan optimasi baterai untuk aplikasi ini.

## Suara adzan
Tidak disertakan karena soal hak cipta. Taruh rekaman berlisensi bebas di `assets/adzan.mp3`
(jangan lupa unggah ke GitHub). Workflow otomatis memakainya sebagai suara alarm.

## Widget
Tekan lama layar utama, pilih Widget, lalu Kirana Rajin Sholat. Widget menampilkan sholat berikutnya
dan hitung mundur; datanya diperbarui sendiri tiap 30 menit dan saat aplikasi dibuka.

## Versi
Naikkan `version` di `pubspec.yaml` dan `VER`/`LOG` di `assets/index.html` setiap rilis.
- 06: hafalan Al-Waqi’ah, Asmaul Husna, bacaan sholat, wirid, tahlil.
- 05: GPS di APK, widget layar utama, dukungan suara adzan sendiri.
- 04: teks lengkap Juz 30, referensi tautan Islam.
- 03: hafalan Juz 30 dan doa harian.
- 02: persiapan APK, alarm native.
- 01: rilis web pertama.

Kritik dan saran: WhatsApp 0856-0498-7866.
