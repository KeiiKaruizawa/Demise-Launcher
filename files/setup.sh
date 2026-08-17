#!/bin/bash
ROOT="$1"
OS=$(uname -s)
ARCH=$(uname -m)

if [ "$OS" = "Darwin" ]; then
    PLATFORM="mac"
else
    PLATFORM="linux"
fi

if [ "$ARCH" = "arm64" ] || [ "$ARCH" = "aarch64" ]; then
    JARCH="aarch64"
else
    JARCH="x64"
fi

mkdir -p "$ROOT/files"

echo "Checking latest Demise release..."
RELEASE_JSON=$(curl -sL -H "Accept: application/vnd.github+json" -A "Demise-Launcher" "https://api.github.com/repos/KeiiKaruizawa/demise/releases/latest")

TAG=$(python3 -c "
import json,sys
d=json.loads(sys.argv[0])
print(d.get('tag_name',''))
" "$RELEASE_JSON" 2>/dev/null)

URL=$(python3 -c "
import json,sys
d=json.loads(sys.argv[0])
platform='$PLATFORM'
assets=d.get('assets',[])
def pick(cond):
    for a in assets:
        n=a['name'].lower()
        if cond(n):
            return a['browser_download_url']
    return ''
u=pick(lambda n: platform in n and n.endswith('.jar'))
if not u:
    u=pick(lambda n: 'demise' in n and n.endswith('.jar'))
if not u:
    u=pick(lambda n: n.endswith('.jar'))
print(u)
" "$RELEASE_JSON" 2>/dev/null)

JAR="$ROOT/Demise.jar"
VERSION_FILE="$ROOT/files/demise.version"
LOCAL_TAG=""
[ -f "$VERSION_FILE" ] && LOCAL_TAG=$(cat "$VERSION_FILE")

if [ -n "$URL" ]; then
    if [ -f "$JAR" ] && [ "$LOCAL_TAG" = "$TAG" ]; then
        echo "Demise.jar is up to date ($TAG)."
    else
        echo "Downloading Demise.jar ($TAG)..."
        curl -sL -A "Demise-Launcher" -o "$ROOT/files/Demise.jar.download" "$URL"
        mv -f "$ROOT/files/Demise.jar.download" "$JAR"
        echo "$TAG" > "$VERSION_FILE"
        echo "Demise.jar is ready ($TAG)."
    fi
else
    if [ -f "$JAR" ]; then
        echo "Could not check for updates, using existing Demise.jar."
    else
        echo "Could not find a Demise.jar release asset. Make sure python3 is installed and you have an internet connection."
        exit 1
    fi
fi

JRE_DIR="$ROOT/files/jre17"
if [ ! -x "$JRE_DIR/bin/java" ]; then
    echo "Downloading Java runtime..."
    JURL="https://api.adoptium.net/v3/binary/latest/17/ga/$PLATFORM/$JARCH/jre/hotspot/normal/eclipse"
    TMP=$(mktemp -d)
    curl -sL -o "$TMP/jre.tar.gz" "$JURL"
    mkdir -p "$TMP/extract"
    tar -xzf "$TMP/jre.tar.gz" -C "$TMP/extract"
    INNER=$(find "$TMP/extract" -mindepth 1 -maxdepth 1 -type d | head -n1)
    if [ "$PLATFORM" = "mac" ] && [ -d "$INNER/Contents/Home" ]; then
        INNER="$INNER/Contents/Home"
    fi
    mkdir -p "$JRE_DIR"
    cp -R "$INNER"/* "$JRE_DIR"/
    rm -rf "$TMP"
fi

ASSETS_DIR="$ROOT/files/assets"
if [ ! -d "$ASSETS_DIR/indexes" ]; then
    if [ "$PLATFORM" = "mac" ]; then
        EXISTING="$HOME/Library/Application Support/minecraft/assets"
    else
        EXISTING="$HOME/.minecraft/assets"
    fi
    if [ -d "$EXISTING/indexes" ]; then
        echo "Linking existing Minecraft assets..."
        ln -s "$EXISTING" "$ASSETS_DIR"
    else
        echo "Downloading Minecraft 1.8 assets, this only happens once..."
        mkdir -p "$ASSETS_DIR/indexes" "$ASSETS_DIR/objects"
        INDEX_URL="https://launchermeta.mojang.com/v1/packages/f6ad102bcaa53b1a58358f16e376d548d44933ec/1.8.json"
        curl -sL -o "$ASSETS_DIR/indexes/1.8.json" "$INDEX_URL"
        HASHES=$(grep -oE '"hash": ?"[0-9a-f]{40}"' "$ASSETS_DIR/indexes/1.8.json" | grep -oE '[0-9a-f]{40}' | sort -u)
        TOTAL=$(echo "$HASHES" | wc -l)
        I=0
        for H in $HASHES; do
            I=$((I + 1))
            SUB=${H:0:2}
            mkdir -p "$ASSETS_DIR/objects/$SUB"
            OBJ="$ASSETS_DIR/objects/$SUB/$H"
            if [ ! -f "$OBJ" ]; then
                curl -sL -o "$OBJ" "https://resources.download.minecraft.net/$SUB/$H"
            fi
            printf "\rDownloading assets: %s / %s" "$I" "$TOTAL"
        done
        echo
    fi
fi
