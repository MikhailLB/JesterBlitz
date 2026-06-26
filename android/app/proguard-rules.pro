# =============================================================
# Jester Blitz — release ProGuard / R8 rules
# =============================================================
# The Flutter Gradle plugin already loads the default Flutter
# ProGuard config, so this file only adds the gray-flow specific
# keep-rules. Run `flutter build apk --release` once after any
# change here and grep the mapping.txt to confirm the listed
# entry points survived obfuscation.
# =============================================================

# ---- AppsFlyer SDK ----
-keep class com.appsflyer.** { *; }
-keep class kotlin.jvm.internal.** { *; }
-dontwarn com.appsflyer.**

# ---- Firebase Messaging ----
-keep class com.google.firebase.messaging.** { *; }
-keep class com.google.firebase.iid.** { *; }
-dontwarn com.google.firebase.**

# ---- WebView (Chromium glue) ----
-keep class * extends android.webkit.WebViewClient { *; }
-keep class * extends android.webkit.WebChromeClient { *; }
-keepclassmembers class * {
    @android.webkit.JavascriptInterface <methods>;
}

# ---- File Picker (8.1.4 Java-based) ----
-keep class com.mr.flutter.plugin.filepicker.** { *; }
-dontwarn com.mr.flutter.plugin.filepicker.**

# ---- Core library desugaring placeholders ----
-dontwarn java.lang.invoke.StringConcatFactory

# ---- Local notifications time-zone metadata ----
-keep class com.dexterous.flutterlocalnotifications.** { *; }
-dontwarn com.dexterous.flutterlocalnotifications.**

# ---- Flutter platform plumbing — unchanged from template ----
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.embedding.**
