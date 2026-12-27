#!/usr/bin/env bash
# Monta o projeto Android (o Flutter gera na hora) com tudo o que o jogo precisa. Usado pelo APK de teste E pelo pacote da Play Store:
# o que se testa num é o que sai no outro. Roda dentro de app/.
set -euo pipefail
flutter create --project-name tickerhunters --org com.tickerhunters --platforms android . --no-overwrite || true
rm -f test/widget_test.dart                # só o exemplo gerado pelo flutter create; os testes do app ficam
M=android/app/src/main/AndroidManifest.xml
R=android/app/src/main/res
antes_do_app() { grep -q "$1" $M || sed -i "0,/<application/s##$2\n    <application#" $M; grep -q "$1" $M; }
no_fim_do_app() { grep -q "$1" $M || sed -i "s#</application>#    $2\n    </application>#" $M; grep -q "$1" $M; }

antes_do_app 'android.permission.INTERNET"' '<uses-permission android:name="android.permission.INTERNET"/>'
# "Salvar imagem" na galeria: só o Android 10 ou mais antigo pede esta permissão
grep -q 'WRITE_EXTERNAL_STORAGE' $M || sed -i 's#<application#<uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE" android:maxSdkVersion="29"/>\n    <application android:requestLegacyExternalStorage="true"#' $M
sed -i 's#android:label="[^"]*"#android:label="TickerHunters"#' $M
# volta do login com o Google: o Android abre o app por este endereço (esquema + host de app/lib/config.dart: linkGoogleApp)
grep -q 'login-callback' $M || sed -i 's#</activity>#<intent-filter><action android:name="android.intent.action.VIEW"/><category android:name="android.intent.category.DEFAULT"/><category android:name="android.intent.category.BROWSABLE"/><data android:scheme="io.supabase.tickerhunters" android:host="login-callback"/></intent-filter>\n        </activity>#' $M
grep -q 'login-callback' $M
# AdMob (vídeo premiado): sem este código no manifesto o app fecha ao abrir
no_fim_do_app 'gms.ads.APPLICATION_ID' "<meta-data android:name=\"com.google.android.gms.ads.APPLICATION_ID\" android:value=\"$(tr -d '[:space:]' < admob_app_id.txt)\"/>"
grep -q 'android:value="ca-app-pub-' $M
# avisos no celular (app/nativo): permissões, quem recebe a hora marcada, o código e o ícone da barra
antes_do_app 'POST_NOTIFICATIONS' '<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>'
antes_do_app 'RECEIVE_BOOT_COMPLETED"' '<uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>'
no_fim_do_app 'AvisoReceptor' '<receiver android:name=".AvisoReceptor" android:exported="false"><intent-filter><action android:name="android.intent.action.BOOT_COMPLETED"/><action android:name="android.intent.action.MY_PACKAGE_REPLACED"/><action android:name="android.intent.action.TIME_SET"/><action android:name="android.intent.action.TIMEZONE_CHANGED"/></intent-filter></receiver>'
K=$(dirname "$(find android/app/src/main -name MainActivity.kt)")
cp nativo/*.kt "$K"/; mkdir -p $R/drawable; cp nativo/ic_aviso.xml $R/drawable/
# avisos do servidor (Firebase): ícone, cor e canal; o endereço do aparelho só é criado quando o jogador liga os avisos
no_fim_do_app 'default_notification_icon' '<meta-data android:name="com.google.firebase.messaging.default_notification_icon" android:resource="@drawable/ic_aviso"/>'
no_fim_do_app 'default_notification_color' '<meta-data android:name="com.google.firebase.messaging.default_notification_color" android:resource="@color/aviso"/>'
no_fim_do_app 'default_notification_channel_id' '<meta-data android:name="com.google.firebase.messaging.default_notification_channel_id" android:value="social"/>'
no_fim_do_app 'firebase_messaging_auto_init_enabled' '<meta-data android:name="firebase_messaging_auto_init_enabled" android:value="false"/>'
echo '<?xml version="1.0" encoding="utf-8"?><resources><color name="aviso">#FFB41F</color></resources>' > $R/values/aviso.xml
# o projeto do Firebase (não é segredo). Sem o arquivo, o jogo monta e funciona só com os avisos de hora marcada
if [ -f firebase/google-services.json ]; then python3 firebase/recursos.py firebase/google-services.json > $R/values/firebase.xml; echo "Firebase: ligado"; else echo "Firebase: sem google-services.json, avisos do servidor desligados"; fi
# faixa de idade informada pela Google Play (biblioteca oficial, gratuita)
G=android/app/build.gradle.kts
grep -q 'age-signals' $G || printf '\ndependencies {\n    implementation("com.google.android.play:age-signals:0.0.6")\n}\n' >> $G
cp proguard-rules.pro android/app/        # o que o compilador não pode tirar do app
flutter pub get
# o codificador do vídeo do replay vem preso ao Android 33, e as bibliotecas do Flutter pedem 34 ou mais: compila com o mesmo do app
V=$(python3 -c "import json,urllib.parse as u; print(next(u.unquote(u.urlparse(p['rootUri']).path) for p in json.load(open('.dart_tool/package_config.json'))['packages'] if p['name']=='flutter_quick_video_encoder'))")/android/build.gradle
sed -i 's/compileSdkVersion 33/compileSdkVersion 36/' "$V"; grep -q 'compileSdkVersion 36' "$V"
dart run flutter_launcher_icons            # ícone do TickerHunters (app/icone/icone.png)
dart run flutter_native_splash:create      # cor de fundo ao abrir (sem clarão branco antes da tela de abertura)
python3 -c "import xml.dom.minidom as x,sys; x.parse('$M')"      # manifesto bem formado
