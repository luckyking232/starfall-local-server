#!/usr/bin/env bash
# 主机侧 JVM 测试：编译纯 Java 核心与测试并运行（仅需 JDK，无 Android 依赖）。
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
REPO="$(cd "$ROOT/.." && pwd)"
BUILD="$ROOT/tests/build"
CERT="$BUILD/test-tls.p12"
CERT_PASS="bridge-local"
UPDATEINFO="$REPO/resources/134405862109014364/updateinfo.json"

rm -rf "$BUILD"
mkdir -p "$BUILD/classes"

# 生成测试用自签证书（CN=elpis.17995cdn.com，与 App 内证书同流程）
keytool -genkeypair -alias bridge -keyalg RSA -keysize 2048 -validity 3650 \
  -dname "CN=elpis.17995cdn.com, OU=FallStar Offline, O=FallStar, C=CN" \
  -ext "SAN=dns:elpis.17995cdn.com" \
  -storetype PKCS12 -keystore "$CERT" \
  -storepass "$CERT_PASS" -keypass "$CERT_PASS" >/dev/null 2>&1

find "$ROOT/app/src/main/java/dev/fallstar/offline/bridge/core" "$ROOT/tests/java" -name '*.java' | cygpath -m -f - | sed 's/.*/"&"/' > "$BUILD/sources.txt"
printf '%s\n' "$ROOT/app/src/main/java/dev/fallstar/offline/bridge/LaunchPlan.java" | cygpath -m -f - | sed 's/.*/"&"/' >> "$BUILD/sources.txt"
javac -encoding UTF-8 -source 11 -target 11 -d "$(cygpath -w "$BUILD/classes")" @"$(cygpath -w "$BUILD/sources.txt")"

java -cp "$BUILD/classes" dev.fallstar.offline.bridge.tests.TestRunner \
  "$CERT" "$CERT_PASS" "$UPDATEINFO"
