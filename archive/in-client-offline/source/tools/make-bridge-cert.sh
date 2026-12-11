#!/usr/bin/env bash
# 生成伴侣应用所需的两个本地密钥库（均不存在时才生成）：
#  1. App 内置 TLS 自签证书 assets/bridge_tls.p12（CN=elpis.17995cdn.com）
#  2. APK 签名密钥库 tools/vendor/keystore/bridge.keystore（独立调试签名，非原游戏签名）
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ASSETS="$ROOT/companion/app/src/main/assets"
KEYSTORE_DIR="$ROOT/tools/vendor/keystore"
PASS="bridge-local"

mkdir -p "$ASSETS" "$KEYSTORE_DIR"

if [[ ! -f "$ASSETS/bridge_tls.p12" ]]; then
  keytool -genkeypair -alias bridge -keyalg RSA -keysize 2048 -validity 3650 \
    -dname "CN=elpis.17995cdn.com, OU=FallStar Offline, O=FallStar, C=CN" \
    -ext "SAN=dns:elpis.17995cdn.com" \
    -storetype PKCS12 -keystore "$ASSETS/bridge_tls.p12" \
    -storepass "$PASS" -keypass "$PASS" >/dev/null 2>&1
  echo "[cert] 生成 TLS 自签证书: $ASSETS/bridge_tls.p12"
else
  echo "[cert] TLS 证书已存在，跳过"
fi

if [[ ! -f "$KEYSTORE_DIR/bridge.keystore" ]]; then
  keytool -genkeypair -alias bridge -keyalg RSA -keysize 2048 -validity 3650 \
    -dname "CN=FallStar Bridge, OU=FallStar Offline, O=FallStar, C=CN" \
    -storetype PKCS12 -keystore "$KEYSTORE_DIR/bridge.keystore" \
    -storepass "$PASS" -keypass "$PASS" >/dev/null 2>&1
  echo "[cert] 生成 APK 签名密钥库: $KEYSTORE_DIR/bridge.keystore"
else
  echo "[cert] 签名密钥库已存在，跳过"
fi

sha256sum "$ASSETS/bridge_tls.p12" "$KEYSTORE_DIR/bridge.keystore"
