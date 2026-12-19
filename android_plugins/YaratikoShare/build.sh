#!/bin/sh
# Builds addons/YaratikoShare/bin/YaratikoShare.aar without Gradle: javac
# against android.jar and the Godot library, then the classes in an AAR.
# Needs JDK 17, the Android SDK (platform 36) and the Godot Android build
# template (android/, installed by the first gradle export).
#   sh android_plugins/YaratikoShare/build.sh
set -e
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
jdk=${JAVA_HOME:-$HOME/Tools/jdk17}
sdk=${ANDROID_HOME:-$HOME/Tools/android-sdk}
godot_aar="$root/android/build/libs/release/godot-lib.template_release.aar"
[ -f "$godot_aar" ] || { echo "no $godot_aar: export once with gradle first" >&2; exit 1; }
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
(cd "$work" && "$jdk/bin/jar" xf "$godot_aar" classes.jar && mv classes.jar godot.jar)
mkdir -p "$work/classes" "$work/aar"
"$jdk/bin/javac" -source 8 -target 8 -Xlint:-options -encoding UTF-8 \
  -bootclasspath "$sdk/platforms/android-36/android.jar" -cp "$work/godot.jar" \
  -d "$work/classes" $(find "$here/src" -name '*.java')
"$jdk/bin/jar" cf "$work/aar/classes.jar" -C "$work/classes" .
cp "$here/AndroidManifest.xml" "$work/aar/"
: > "$work/aar/R.txt"
mkdir -p "$root/addons/YaratikoShare/bin"
rm -f "$root/addons/YaratikoShare/bin/YaratikoShare.aar"
(cd "$work/aar" && "$jdk/bin/jar" cfM "$root/addons/YaratikoShare/bin/YaratikoShare.aar" AndroidManifest.xml R.txt classes.jar)
echo "Wrote addons/YaratikoShare/bin/YaratikoShare.aar"
