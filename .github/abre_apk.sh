#!/bin/bash
# Instala o APK num Android de teste e confere se ele abre e continua aberto. Uso: abre_apk.sh app-x86_64-release.apk
set -eu
APK=$1; PKG=com.tickerhunters.tickerhunters; SDK=$ANDROID_HOME; IMG="system-images;android-34;google_apis;x86_64"
export PATH=$SDK/platform-tools:$SDK/emulator:$SDK/cmdline-tools/latest/bin:$PATH
echo 'KERNEL=="kvm", GROUP="kvm", MODE="0666", OPTIONS+="static_node=kvm"' | sudo tee /etc/udev/rules.d/99-kvm.rules > /dev/null
sudo udevadm control --reload-rules; sudo udevadm trigger --name-match=kvm
(yes || true) | sdkmanager --install platform-tools emulator "$IMG" > /dev/null
echo no | avdmanager create avd -n teste -k "$IMG" --force > /dev/null
emulator -avd teste -no-window -no-audio -no-boot-anim -no-snapshot -gpu swiftshader_indirect -memory 3072 > emulador.txt 2>&1 &
timeout 120 adb wait-for-device
for i in $(seq 1 90); do [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; sleep 3; done
[ "$(adb shell getprop sys.boot_completed | tr -d '\r')" = 1 ] || { echo "O Android de teste não ligou"; tail -20 emulador.txt; exit 1; }
adb install -r "$APK"; adb logcat -c
adb shell am start -W -n $PKG/.MainActivity; sleep 5; A=$(adb shell pidof $PKG | tr -d '\r' || true)
sleep 35; B=$(adb shell pidof $PKG | tr -d '\r' || true)
adb exec-out screencap -p > abertura.png; adb logcat -d -b crash > falhas.txt; adb logcat -d | grep -E "$PKG|flutter|AndroidRuntime" > registro.txt || true
adb emu kill > /dev/null 2>&1 || true
if [ -z "$A" ] || [ "$A" != "$B" ] || grep -q "Process: $PKG" falhas.txt; then echo "::error::O app fechou ao abrir"; cat falhas.txt | head -60; exit 1; fi
echo "O app abriu e continuou aberto (processo $B)"
