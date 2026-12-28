package com.tickerhunters.tickerhunters

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import com.google.android.play.agesignals.AgeSignalsAccessRequest
import com.google.android.play.agesignals.AgeSignalsManagerFactory
import com.google.android.play.agesignals.AgeSignalsRequest
import com.google.android.play.agesignals.model.AgeSignalsStatus
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** A tela do app e a ponte com o jogo para os avisos do celular (Avisos.kt). Copiado para o projeto Android na compilação. */
class MainActivity : FlutterActivity() {
    private var canal: MethodChannel? = null
    private var pedido: MethodChannel.Result? = null
    private var abriu: String? = null // o aviso que abriu o app, até o jogo perguntar

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        if (abriu == null) abriu = destino(intent)
        canal = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "tickerhunters/avisos").apply {
            setMethodCallHandler { c, r ->
                try {
                    when (c.method) {
                        "agendar" -> { Avisos.agendar(this@MainActivity, c.argument<String>("nome") ?: "Jogo", c.argument<String>("social") ?: "Amigos", c.argument<String>("lista") ?: "[]"); r.success(null) }
                        "situacao" -> r.success(situacao())
                        "pedir" -> pedir(r)
                        "idade" -> idade(r)
                        "ajustes" -> { startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null))); r.success(null) }
                        "aberto" -> { r.success(abriu); abriu = null }
                        else -> r.notImplemented()
                    }
                } catch (e: Exception) {
                    r.error("avisos", e.toString(), null)
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        destino(intent)?.let { abriu = it; canal?.invokeMethod("abriu", null) }
    }

    override fun onStart() { super.onStart(); Avisos.aberto = true }

    override fun onStop() { Avisos.aberto = false; super.onStop() }

    /** Voltar ao app pelos recentes repete o pedido antigo: esse não conta. */
    private fun destino(i: Intent?): String? =
        if (i == null || i.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) null else i.getStringExtra("aviso")

    /** "sim", "nao" (o jogador bloqueou nos ajustes) ou "perguntar" (o Android 13 ou mais novo pede a permissão). */
    private fun situacao(): String = when {
        Build.VERSION.SDK_INT >= 33 && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED -> "perguntar"
        Avisos.ligados(this) -> "sim"
        else -> "nao"
    }

    /** A faixa de idade da conta da Google Play: {"ate": 15}, {"ate": null} = 18 ou mais. Nulo = não compartilhada ou loja sem resposta. */
    private fun idade(r: MethodChannel.Result) {
        val loja = AgeSignalsManagerFactory.create(applicationContext)
        loja.requestAgeSignalsAccess(AgeSignalsAccessRequest.builder().setActivity(this).build())
            .addOnSuccessListener { a ->
                if (a.ageSignalsStatus() != AgeSignalsStatus.SHARED) return@addOnSuccessListener r.success(null)
                loja.checkAgeSignals(AgeSignalsRequest.builder().build())
                    .addOnSuccessListener { s -> r.success(if (s.ageLower() == null) null else mapOf("ate" to s.ageUpper())) }
                    .addOnFailureListener { r.success(null) }
            }
            .addOnFailureListener { r.success(null) }
    }

    private fun pedir(r: MethodChannel.Result) {
        if (situacao() != "perguntar" || pedido != null) return r.success(situacao() == "sim")
        pedido = r
        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 71)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != 71) return
        pedido?.success(situacao() == "sim")
        pedido = null
    }
}
