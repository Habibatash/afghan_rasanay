# Keep metadata used by annotation/reflection-based plugins.
-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod

# Flutter's generated plugin registrant is loaded by the embedding.
-keep class io.flutter.plugins.GeneratedPluginRegistrant { *; }

# Preserve the Android notification action receiver, which is registered in the manifest.
-keep class com.dexterous.flutterlocalnotifications.ActionBroadcastReceiver { *; }

# Preserve Firebase Messaging background entry points dispatched by Android services.
-keep class io.flutter.plugins.firebase.messaging.FlutterFirebaseMessagingBackgroundService { *; }
-keep class io.flutter.plugins.firebase.messaging.FlutterFirebaseMessagingBackgroundExecutor { *; }

# Retain members explicitly marked by AndroidX Keep annotations.
-keep @androidx.annotation.Keep class * { *; }
-keepclassmembers class * { @androidx.annotation.Keep *; }

-dontwarn javax.annotation.**
