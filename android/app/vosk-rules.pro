# JNA resolves native entry points and pointer wrappers by name.
-keep class org.vosk.** { *; }
-keep class !com.sun.jna.Native,!com.sun.jna.Native$AWT,com.sun.jna.** { *; }

# Allow R8 to remove JNA's desktop-only Window and Component accessors.
# Preserve JNI callback targets and the names of all reachable Native methods.
-keep class com.sun.jna.Native {
    <fields>;
    !public !native <methods>;
}
-keepclassmembers,allowshrinking class com.sun.jna.Native { *; }
-checkdiscard class com.sun.jna.Native$AWT
