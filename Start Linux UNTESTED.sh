#!/bin/bash
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
GAMEDIR="$ROOT/game"

mkdir -p "$GAMEDIR"

bash "$ROOT/files/setup.sh" "$ROOT" || { read -p "Press enter to exit..."; exit 1; }

if [ ! -e "$GAMEDIR/assets" ]; then
    ln -s "$ROOT/files/assets" "$GAMEDIR/assets"
fi

JAVA_EXE="$ROOT/files/jre17/bin/java"
if [ ! -x "$JAVA_EXE" ]; then
    JAVA_EXE="java"
fi

cd "$GAMEDIR"
"$JAVA_EXE" -Xms1G -Xmx4G -XX:+UseG1GC -XX:+UnlockExperimentalVMOptions -XX:MaxGCPauseMillis=50 -XX:+DisableExplicitGC -cp "$ROOT/Demise.jar" Start --gameDir "." --width 854 --height 480

read -p "Press enter to exit..."
