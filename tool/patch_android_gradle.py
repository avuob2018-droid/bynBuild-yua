from pathlib import Path
p = Path("android/app/build.gradle.kts")
if not p.exists():
    raise SystemExit("Expected Flutter Kotlin Gradle file android/app/build.gradle.kts")
s = p.read_text()
marker = "dependencies {"
deps = '''dependencies {
    implementation("org.smali:baksmali:2.5.2")
    implementation("org.smali:dexlib2:2.5.2")
'''
if "org.smali:baksmali" not in s:
    if marker in s:
        s = s.replace(marker, deps, 1)
    else:
        s += "\\n" + deps + "}\\n"
p.write_text(s)
