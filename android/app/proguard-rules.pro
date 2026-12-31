# CoinPouch (com.hueylorishi.coinpouch) R8 / ProGuard keep rules

# Keep MainActivity & Share Intent platform channel entry points
-keep class com.hueylorishi.coinpouch.MainActivity { *; }

# Keep Google ML Kit Text Recognition (Latin + Chinese) JNI/model classes
-keep class com.google.mlkit.** { *; }
-dontwarn com.google.mlkit.**
-dontwarn com.google.android.gms.**

# Keep flutter_local_notifications receivers and Gson serialization models
-keep class com.dexterous.flutterlocalnotifications.** { *; }

# Keep flutter_secure_storage / Tink crypto classes
-dontwarn com.google.errorprone.annotations.**
-dontwarn javax.annotation.**

# Keep sherpa-onnx JNI classes and Kotlin data models for offline streaming ASR
-keep class com.k2fsa.sherpa.onnx.** { *; }
