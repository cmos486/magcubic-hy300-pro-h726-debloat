#!/bin/sh
# Compila HDMI-shortcut.apk. Requiere ANDROID_SDK con build-tools 34.0.0 y platforms;android-34, y JDK.
set -e
cd "$(dirname "$0")"
SDK=${ANDROID_SDK:?define ANDROID_SDK}
BT=$SDK/build-tools/34.0.0
JAR=$SDK/platforms/android-34/android.jar
OUT=build; rm -rf $OUT; mkdir -p $OUT/classes $OUT/dex
$BT/aapt2 compile --dir res -o $OUT/res.zip
$BT/aapt2 link -I $JAR --manifest AndroidManifest.xml -o $OUT/unsigned.apk $OUT/res.zip
javac --release 11 -cp $JAR -d $OUT/classes src/es/cmos486/hdmishortcut/*.java
$BT/d8 --release --min-api 24 --lib $JAR --output $OUT/dex $(find $OUT/classes -name '*.class')
(cd $OUT/dex && zip -q ../unsigned.apk classes.dex)
$BT/zipalign -f 4 $OUT/unsigned.apk $OUT/aligned.apk
KS=${KEYSTORE:-$OUT/debug.keystore}
[ -f "$KS" ] || keytool -genkeypair -keystore "$KS" -storepass android -keypass android \
  -alias key -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=hdmi-shortcut" >/dev/null 2>&1
$BT/apksigner sign --ks "$KS" --ks-pass pass:android --out HDMI-shortcut.apk $OUT/aligned.apk
echo "OK: $(pwd)/HDMI-shortcut.apk"
