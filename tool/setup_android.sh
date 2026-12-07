#!/usr/bin/env bash
# Membuat folder android/ lalu menambah izin INTERNET (untuk audio) dan nama aplikasi.
set -e
flutter create . --platforms=android,web --project-name hifz --org id.hifz
M=android/app/src/main/AndroidManifest.xml
grep -q 'android.permission.INTERNET' "$M" || sed -i 's#<application#<uses-permission android:name="android.permission.INTERNET"/>\n    <application#' "$M"
grep -q 'android.permission.RECORD_AUDIO' "$M" || sed -i 's#<application#<uses-permission android:name="android.permission.RECORD_AUDIO"/>\n    <application#' "$M"
grep -q 'android.speech.RecognitionService' "$M" || sed -i 's#</manifest>#    <queries><intent><action android:name="android.speech.RecognitionService"/></intent></queries>\n</manifest>#' "$M"
sed -i 's#android:label="[^"]*"#android:label="HIFZ"#' "$M"
echo "Android siap. Jalankan: flutter run  atau  flutter build apk --release"
