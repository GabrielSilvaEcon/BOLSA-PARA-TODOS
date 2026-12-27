package com.tickerhunters.tickerhunters

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject

/**
 * Avisos que o próprio celular dá, com hora marcada pelo jogo (app/lib/avisos_celular.dart). Sem servidor de notificação e sem custo.
 * A lista fica guardada no aparelho para ser remarcada quando ele reinicia. Hora aproximada: não pede a permissão de alarme exato.
 */
object Avisos {
    private const val CANAL = "jogo"
    private const val MAX = 30
    private const val ATRASO_MAX = 6 * 3_600_000L // celular desligado na hora: depois disto o aviso não faz mais sentido

    @Volatile var aberto = false // com o jogo na tela o aviso não aparece

    private fun guardado(c: Context) = c.getSharedPreferences("avisos_celular", Context.MODE_PRIVATE)
    private fun gerente(c: Context) = c.getSystemService(NotificationManager::class.java)

    fun ligados(c: Context): Boolean = gerente(c).areNotificationsEnabled()

    /** Troca todos os avisos marcados pelos da lista: [{"quando": milissegundos, "titulo", "texto", "abrir"}]. */
    fun agendar(c: Context, nomeDoCanal: String, nomeSocial: String, lista: String) {
        JSONArray(lista) // lista estragada: recusa antes de apagar a que valia
        guardado(c).edit().putLong("ultimo", 0L).putString("lista", lista).putString("canal", nomeDoCanal).apply()
        // o canal dos avisos do servidor (Firebase): o jogador pode silenciar só ele nos ajustes do Android
        if (Build.VERSION.SDK_INT >= 26) gerente(c).createNotificationChannel(NotificationChannel("social", nomeSocial, NotificationManager.IMPORTANCE_DEFAULT))
        marcar(c)
    }

    fun marcar(c: Context) {
        val alarme = c.getSystemService(AlarmManager::class.java)
        val lista = JSONArray(guardado(c).getString("lista", "[]"))
        val agora = System.currentTimeMillis()
        for (i in 0 until MAX) {
            val a: JSONObject? = lista.optJSONObject(i)
            val quando = a?.optLong("quando") ?: 0L
            if (a != null && quando > agora - ATRASO_MAX && !passou(c, quando)) alarme.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, quando, toque(c, i, a))
            else alarme.cancel(toque(c, i, null))
        }
    }

    /** Já mostrado: não repete quando o celular reinicia. */
    private fun passou(c: Context, quando: Long) = quando <= guardado(c).getLong("ultimo", 0L)

    private fun toque(c: Context, i: Int, a: JSONObject?): PendingIntent {
        val x = Intent(c, AvisoReceptor::class.java).setAction("com.tickerhunters.AVISO")
        if (a != null) x.putExtra("titulo", a.optString("titulo")).putExtra("texto", a.optString("texto")).putExtra("aviso", a.optString("abrir")).putExtra("quando", a.optLong("quando"))
        return PendingIntent.getBroadcast(c, i, x, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    }

    fun mostrar(c: Context, x: Intent) {
        guardado(c).edit().putLong("ultimo", x.getLongExtra("quando", 0L)).apply()
        if (aberto || !ligados(c)) return
        val g = gerente(c)
        val b = if (Build.VERSION.SDK_INT >= 26) {
            g.createNotificationChannel(NotificationChannel(CANAL, guardado(c).getString("canal", "Jogo"), NotificationManager.IMPORTANCE_DEFAULT))
            Notification.Builder(c, CANAL)
        } else {
            @Suppress("DEPRECATION") Notification.Builder(c)
        }
        val abrir = Intent(c, MainActivity::class.java).setAction("com.tickerhunters.ABRIR").addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP).putExtra("aviso", x.getStringExtra("aviso"))
        val texto = x.getStringExtra("texto")
        g.notify(1, b.setSmallIcon(R.drawable.ic_aviso).setColor(0xFFFFB41F.toInt()).setContentTitle(x.getStringExtra("titulo")).setContentText(texto)
            .setStyle(Notification.BigTextStyle().bigText(texto)).setAutoCancel(true).setShowWhen(true)
            .setContentIntent(PendingIntent.getActivity(c, 0, abrir, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)).build())
    }
}

/** Chega aqui na hora marcada; e quando o celular reinicia, o app é atualizado ou o relógio muda, para marcar tudo de novo. */
class AvisoReceptor : BroadcastReceiver() {
    override fun onReceive(c: Context, x: Intent) {
        try {
            if (x.action == "com.tickerhunters.AVISO") Avisos.mostrar(c, x) else Avisos.marcar(c)
        } catch (_: Exception) {
        } // um aviso a menos nunca derruba o app
    }
}
