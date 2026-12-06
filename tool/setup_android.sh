#!/usr/bin/env bash
# Membuat folder android/ lalu menambah izin INTERNET (untuk audio) dan nama aplikasi.
set -e
flutter create . --platforms=android,web --project-name hifz --org id.hifz
M=android/app/src/main/AndroidManifest.xml
grep -q 'android.permission.INTERNET' "$M" || sed -i 's#<application#<uses-permission android:name="android.permission.INTERNET"/>\n    <application#' "$M"
sed -i 's#android:label="[^"]*"#android:label="HIFZ"#' "$M"
echo "Android siap. Jalankan: flutter run  atau  flutter build apk --release"
