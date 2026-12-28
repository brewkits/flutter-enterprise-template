# R8 rules of the reference app.
#
# Only what the libraries do not say themselves. Flutter, Firebase, Play
# services, Crashlytics, WorkManager, Room and OkHttp each ship the rules they
# need inside their package, and R8 applies them. Keeping whole packages here
# as well (`-keep class com.google.android.gms.** { *; }`) kept thousands of
# classes nothing uses in every download. Dart code never reaches R8, so
# Dart classes (injectable modules, envied's _Env, DTOs) need no rule.
#
# After a change: build a release, then sign in, send a queued write in the
# background and check a notification on a device. A missing rule shows up at
# run time, not in the build.

# Readable crash reports: line numbers stay, file names do not.
-keepattributes SourceFile,LineNumberTable
-renamesourcefileattribute SourceFile
# Exception names are what a crash report is grouped by.
-keep public class * extends java.lang.Exception

# Gson reads generic types and field names at run time.
# flutter_local_notifications stores scheduled notifications with it.
-keepattributes Signature,*Annotation*,InnerClasses,EnclosingMethod
-keepclassmembers,allowobfuscation class * {
  @com.google.gson.annotations.SerializedName <fields>;
}
-keep class com.dexterous.flutterlocalnotifications.** { *; }

# Tink (secure storage) finds protobuf fields by name.
-keepclassmembers class * extends com.google.crypto.tink.shaded.protobuf.GeneratedMessageLite {
  <fields>;
}

# Optional classes that libraries mention and Android does not have.
-dontwarn javax.annotation.**
-dontwarn org.bouncycastle.**
-dontwarn org.conscrypt.**
-dontwarn org.openjsse.**
