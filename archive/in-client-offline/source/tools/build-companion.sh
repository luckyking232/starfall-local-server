#!/usr/bin/env bash
# 构建星落离线桥伴侣 APK（dev.fallstar.offline.bridge）。
# 不依赖 Gradle：aapt2 + javac + d8 + zipalign + apksigner，全部来自
# tools/vendor/android-sdk（固定 35.0.0，下载时已按 Google 官方清单校验）。
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
COMP="$ROOT/companion"
SDK="$ROOT/tools/vendor/android-sdk"
BT="$SDK/build-tools/35.0.0"
AJAR="$SDK/platforms/android-35/android.jar"
BUILD="$COMP/build"
KEYSTORE="$ROOT/tools/vendor/keystore/bridge.keystore"
PASS="bridge-local"
UPDATEINFO_SRC="$ROOT/resources/134405862109014364/updateinfo.json"
UPDATEINFO_ASSET="$COMP/app/src/main/assets/updateinfo.json"

for tool in "$BT/aapt2.exe" "$BT/zipalign.exe" "$BT/lib/d8.jar" "$BT/lib/apksigner.jar" "$AJAR"; do
  if [[ ! -f "$tool" ]]; then
    echo "[build] 缺少工具：$tool（先运行 tools/fetch-android-sdk.sh）" >&2
    exit 1
  fi
done

# 1. 同步 updateinfo.json 原始字节并校验与 resources 源一致
mkdir -p "$COMP/app/src/main/assets"
cp "$UPDATEINFO_SRC" "$UPDATEINFO_ASSET"
src_sum=$(sha256sum "$UPDATEINFO_SRC" | awk '{print $1}')
asset_sum=$(sha256sum "$UPDATEINFO_ASSET" | awk '{print $1}')
if [[ "$src_sum" != "$asset_sum" ]]; then
  echo "[build] updateinfo.json 资产与 resources 源不一致" >&2
  exit 1
fi
echo "[build] updateinfo.json sha256=$asset_sum"

# 2. 本地证书/签名密钥库
bash "$ROOT/tools/make-bridge-cert.sh" >/dev/null

# 3. aapt2 打包资源与清单
rm -rf "$BUILD"
mkdir -p "$BUILD/classes" "$BUILD/dex"
"$BT/aapt2.exe" link -o "$BUILD/unsigned.apk" \
  -I "$AJAR" \
  --manifest "$COMP/app/src/main/AndroidManifest.xml" \
  -A "$COMP/app/src/main/assets" \
  --min-sdk-version 26 --target-sdk-version 34 \
  --version-code 1 --version-name 0.1

# 4. 编译 Java
find "$COMP/app/src/main/java" -name '*.java' | cygpath -m -f - | sed 's/.*/"&"/' > "$BUILD/sources.txt"
javac -encoding UTF-8 -source 11 -target 11 \
  -cp "$(cygpath -w "$AJAR")" \
  -d "$(cygpath -w "$BUILD/classes")" @"$(cygpath -w "$BUILD/sources.txt")"

# 5. d8 转 dex
# D8 consumes one literal path per line in its argfile, including any spaces.
find "$BUILD/classes" -name '*.class' | cygpath -m -f - > "$BUILD/classes.txt"
java -cp "$(cygpath -w "$BT/lib/d8.jar")" com.android.tools.r8.D8 \
  --min-api 26 --lib "$(cygpath -w "$AJAR")" \
  --output "$(cygpath -w "$BUILD/dex")" @"$(cygpath -w "$BUILD/classes.txt")"

# 6. 把 classes.dex 加入 APK 并对齐
jar uf "$BUILD/unsigned.apk" -C "$BUILD/dex" classes.dex
"$BT/zipalign.exe" -f 4 "$BUILD/unsigned.apk" "$BUILD/aligned.apk"

# 7. 签名并校验
OUT="$BUILD/dev.fallstar.offline.bridge.apk"
java -jar "$(cygpath -w "$BT/lib/apksigner.jar")" sign \
  --ks "$(cygpath -w "$KEYSTORE")" --ks-pass "pass:$PASS" --key-pass "pass:$PASS" \
  --out "$(cygpath -w "$OUT")" "$(cygpath -w "$BUILD/aligned.apk")"
java -jar "$(cygpath -w "$BT/lib/apksigner.jar")" verify --print-certs "$(cygpath -w "$OUT")"
"$BT/aapt.exe" dump badging "$OUT" | sed -n '1,2p'

echo "[build] 完成: $OUT"
sha256sum "$OUT"
