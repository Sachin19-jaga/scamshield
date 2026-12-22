# google_mlkit_text_recognition refers to the Chinese, Devanagari, Japanese and Korean
# recognizers, but the app only ships the Latin model (Tamil is read by Tesseract).
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# Tesseract4Android calls back into these classes from native code.
-keep class com.googlecode.tesseract.android.** { *; }

# Started by Android from the manifest; keep for the background Dart entry point.
-keep class com.scamshield.scamshield.ScamNotificationListener { *; }
