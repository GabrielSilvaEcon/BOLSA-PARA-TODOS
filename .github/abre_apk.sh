#!/bin/bash
# Instala o APK num Android de teste e confere se ele abre, continua aberto e mostra alguma coisa. Uso: abre_apk.sh app-x86_64-release.apk
# Se o Android de teste cair sozinho, tenta de novo (até 6 vezes). Se quem fechar for o app, reprova na hora.
set -u
APK=$1; PKG=com.tickerhunters.tickerhunters; SDK=$ANDROID_HOME; IMG="system-images;android-34;google_apis;x86_64"
export ANDROID_AVD_HOME=$HOME/avd; mkdir -p $ANDROID_AVD_HOME   # sem isto, quem cria e quem liga o aparelho procuram em pastas diferentes
export PATH=$SDK/platform-tools:$SDK/emulator:$SDK/cmdline-tools/latest/bin:$PATH
echo 'KERNEL=="kvm", GROUP="kvm", MODE="0666", OPTIONS+="static_node=kvm"' | sudo tee /etc/udev/rules.d/99-kvm.rules > /dev/null
sudo udevadm control --reload-rules; sudo udevadm trigger --name-match=kvm
pkill -f GradleDaemon || true   # a compilação já acabou: devolve a memória
(yes 2>/dev/null || true) | sdkmanager --install platform-tools emulator "$IMG" > /dev/null
python3 -m pip install -q --break-system-packages pillow

adb() { timeout -k 5 "${LIMITE:-40}" adb "$@"; }   # um Android de teste congelado não responde nunca: sem limite, a montagem inteira fica parada

caiu() { echo "O Android de teste caiu: $1"; free -m | sed -n 2p; tail -25 emulador.txt; adb emu kill > /dev/null 2>&1; pkill -f qemu-system; sleep 3; return 2; }
fechou() { echo "::error::O app fechou ao abrir"; head -60 falhas.txt; return 1; }

avisa() {   # avisos do jogo (app/nativo/Avisos.kt) num Android de verdade: marca depois de "reiniciar", espera a hora e confere se apareceu. Só informa: não reprova a montagem
  local D=/data/data/$PKG/shared_prefs U Q k
  adb root > /dev/null; sleep 4; adb wait-for-device || return 1
  adb shell pm grant $PKG android.permission.POST_NOTIFICATIONS; adb shell input keyevent HOME; sleep 2
  adb shell "kill \$(pidof $PKG)"; sleep 2   # o jogo fechado, como na vida real
  U=$(adb shell stat -c %u /data/data/$PKG | tr -d '\r'); Q=$(( $(adb shell date +%s | tr -d '\r') + 40 ))000
  printf '<?xml version="1.0" encoding="utf-8" standalone="yes" ?>\n<map><string name="canal">Avisos do jogo</string><string name="lista">[{&quot;quando&quot;:%s,&quot;titulo&quot;:&quot;A guerra de clãs começou&quot;,&quot;texto&quot;:&quot;Todos os clãs no mesmo ativo. Entre e lucre para o seu.&quot;,&quot;abrir&quot;:&quot;guerra&quot;}]</string></map>' "$Q" > avisos.xml
  adb push avisos.xml /data/local/tmp/avisos.xml > /dev/null
  adb shell "mkdir -p $D; cp /data/local/tmp/avisos.xml $D/avisos_celular.xml; chown -R $U:$U $D; chmod 771 $D; chmod 660 $D/avisos_celular.xml; restorecon -R $D"
  adb shell am broadcast -a android.intent.action.BOOT_COMPLETED -n $PKG/.AvisoReceptor > /dev/null; sleep 3
  adb shell dumpsys alarm | grep -q "com.tickerhunters.AVISO" && echo "AVISOS: marcado de novo depois de reiniciar" || echo "AVISOS: nada marcado depois de reiniciar"
  for k in $(seq 1 24); do
    adb shell dumpsys notification --noredact > avisos.txt
    grep -q "NotificationRecord.*pkg=$PKG" avisos.txt && { echo "AVISOS: apareceu sozinho na hora marcada"; adb shell cmd statusbar expand-notifications; sleep 3; adb exec-out screencap -p > aviso.png; return 0; }
    sleep 5
  done
  return 1
}

tenta() {   # 0 = abriu, 1 = o app falhou, 2 = o aparelho caiu
  echo no | avdmanager create avd -n teste -k "$IMG" --force > /dev/null
  # sem Vulkan: o desenho por software do aparelho de teste cai com ele
  emulator -avd teste -no-window -no-audio -no-boot-anim -no-snapshot -gpu swiftshader_indirect -feature -Vulkan -memory 3072 -partition-size 4096 > emulador.txt 2>&1 &
  LIMITE=120 adb wait-for-device || { caiu "não ligou"; return 2; }
  local i A B
  for i in $(seq 1 60); do [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; sleep 3; done
  [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] || { caiu "não terminou de ligar"; return 2; }
  LIMITE=180 adb install -r "$APK" || { caiu "não instalou"; return 2; }
  adb logcat -c; LIMITE=90 adb shell am start -W -n $PKG/.MainActivity; sleep 5; A=$(set -o pipefail; adb shell pidof $PKG | tr -d '\r'); [ $? = 124 ] && { caiu "congelou com o app aberto"; return 2; }
  for i in 1 2 3 4 5 6; do
    adb logcat -d -b crash > falhas.txt 2>/dev/null || { caiu "com o app aberto"; return 2; }
    grep -q "Process: $PKG" falhas.txt && { fechou; return 1; }
    adb exec-out screencap -p > foto.png 2>/dev/null && [ -s foto.png ] && mv foto.png abertura.png
    sleep 6
  done
  adb get-state > /dev/null 2>&1 || { caiu "com o app aberto"; return 2; }
  B=$(set -o pipefail; adb shell pidof $PKG | tr -d '\r'); [ $? = 124 ] && { caiu "congelou com o app aberto"; return 2; }
  adb logcat -d | grep -E "flutter|AndroidRuntime" > registro.txt; tail -25 registro.txt
  [ -n "$A" ] && [ "$A" = "$B" ] && { avisa && true || echo "::warning::O aviso do celular não apareceu no Android de teste"; }
  adb emu kill > /dev/null 2>&1
  [ -n "$A" ] && [ "$A" = "$B" ] || { fechou; return 1; }
  echo "O app abriu e continuou aberto (processo $B)"
}
for n in 1 2 3 4 5 6; do tenta; X=$?; [ $X = 2 ] || break; echo "tentativa $n sem resposta"; done
[ $X = 0 ] || { [ $X = 2 ] && echo "::error::O Android de teste não respondeu: nada foi conferido"; exit 1; }

# não basta continuar aberto: a tela precisa ter imagem. A foto pequena vai também no registro, para conferir sem baixar nada
python3 - <<'PY'
import base64, io, sys
from PIL import Image
i = Image.open("abertura.png").convert("RGB"); p = i.resize((270, round(270 * i.height / i.width))); n = len(p.getcolors(1 << 20))
b = io.BytesIO(); p.save(b, "WEBP", quality=60); t = base64.b64encode(b.getvalue()).decode()
for k in range(0, len(t), 4000): print("FOTO:" + t[k:k + 4000])
print("cores na tela:", n)
try:
    i = Image.open("aviso.png").convert("RGB"); b = io.BytesIO(); i.resize((320, round(320 * i.height / i.width))).save(b, "WEBP", quality=70); t = base64.b64encode(b.getvalue()).decode()
    for k in range(0, len(t), 4000): print("AVISO:" + t[k:k + 4000])
except Exception as e:
    print("sem foto do aviso:", e)
if n < 1500:
    print("::error::O app abriu, mas a tela está vazia"); sys.exit(1)
PY
