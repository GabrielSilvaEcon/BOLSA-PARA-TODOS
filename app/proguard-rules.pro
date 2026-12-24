# Copiado para android/app/ na compilação (o projeto Android é gerado na hora). O compilador tira do app o que parece sem uso;
# estas classes são criadas pelo nome quando o app abre e, sem elas, ele fecha antes da primeira tela (anúncios do Google → WorkManager → Room).
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep class * implements androidx.startup.Initializer { <init>(); }
-keep class * extends androidx.work.ListenableWorker { <init>(...); }
-keep class * extends androidx.work.InputMerger { <init>(); }
