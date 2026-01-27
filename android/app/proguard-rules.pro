# Ignore missing Sceneform classes from the old ARCore plugin
-dontwarn com.google.ar.sceneform.**
-keep class com.google.ar.sceneform.** { *; }
-dontwarn com.difrancescogianmarco.arcore_flutter_plugin.**

# Optimization for Release build
-keepattributes Signature, *Annotation*
-dontoptimize
