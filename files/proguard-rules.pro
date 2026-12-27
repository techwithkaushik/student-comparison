# JNI symbol names are resolved from the Java class and native method name.
# Keep the Flutter host activity and its native declarations stable in minified builds.
-keep class org.techwithkaushik.student_comparison.MainActivity {
    private native <methods>;
}
