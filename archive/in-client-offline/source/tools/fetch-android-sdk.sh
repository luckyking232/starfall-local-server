#!/usr/bin/env bash
# 下载《星落》离线伴侣应用所需的最小 Android SDK 组件到 tools/vendor/android-sdk。
# 来源：dl.google.com 官方仓库；版本固定；大小与 SHA-1 依据 Google 官方
# repository2-1.xml 清单校验（与 sdkmanager 使用的信任模型一致），下载后再记录 SHA-256。
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VENDOR="$ROOT/tools/vendor/android-sdk"
ARCHIVES="$VENDOR/archives"
BASE_URL="https://dl.google.com/android/repository"
sdk_jar=jar
if (( $# )); then
  sdk_jar="$(cygpath -au "$1")"
fi

# name|url-file|size|sha1|dest-dir
COMPONENTS=(
  "build-tools;35.0.0|build-tools_r35_windows.zip|59878107|af059bb67cf7786f45ee0db85e2d24985df1b4b6|build-tools/35.0.0"
  "platforms;android-35|platform-35_r02.zip|64273788|0bb560a90a7a2cbd0dd8348224d518b638fe7949|platforms/android-35"
)

mkdir -p "$ARCHIVES"

for entry in "${COMPONENTS[@]}"; do
  IFS='|' read -r name file size sha1 dest <<<"$entry"
  archive="$ARCHIVES/$file"
  if [[ ! -f "$archive" ]]; then
    echo "[fetch] $name <- $BASE_URL/$file"
    curl -fSL --retry 3 --connect-timeout 20 -o "$archive.tmp" "$BASE_URL/$file"
    mv "$archive.tmp" "$archive"
  fi
  actual_size=$(stat -c '%s' "$archive")
  actual_sha1=$(sha1sum "$archive" | awk '{print $1}')
  if [[ "$actual_size" != "$size" || "$actual_sha1" != "$sha1" ]]; then
    echo "[fetch] 校验失败: $file size=$actual_size sha1=$actual_sha1" >&2
    exit 1
  fi
  sha256=$(sha256sum "$archive" | awk '{print $1}')
  echo "[fetch] 校验通过: $file sha256=$sha256"

  target="$VENDOR/$dest"
  if [[ -f "$target/.extracted-$sha1" ]]; then
    echo "[fetch] 已解压，跳过: $dest"
    continue
  fi
  tmp_extract="$VENDOR/.extract-tmp"
  rm -rf "$tmp_extract"
  mkdir -p "$tmp_extract"
  (
    cd "$tmp_extract"
    "$sdk_jar" xf "$(cygpath -w "$archive")"
  )
  # 压缩包内只有一个顶层目录（如 android-15），将其移动到目标位置
  top="$(find "$tmp_extract" -mindepth 1 -maxdepth 1 | head -1)"
  rm -rf "$target"
  mkdir -p "$(dirname "$target")"
  mv "$top" "$target"
  rm -rf "$tmp_extract"
  touch "$target/.extracted-$sha1"
  echo "[fetch] 解压完成: $dest"
done

echo "[fetch] 全部就绪: $VENDOR"
