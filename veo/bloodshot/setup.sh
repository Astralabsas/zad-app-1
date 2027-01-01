#!/usr/bin/env bash
# Installs what Bloodshot's Linux CI installs (ubuntu-24.04), builds the Zad ad into /tmp/bloodshot/target/zad_ad.
set -euo pipefail
sudo apt-get update -qq
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends \
  clang-20 zlib1g-dev rsync unzip curl xz-utils libfribidi-dev libfreetype-dev libharfbuzz-dev libfontconfig-dev \
  libpng-dev libcairo2-dev libexif-dev libglu1-mesa-dev libicu-dev libwayland-dev libxcb1-dev libxkbcommon-dev \
  pkg-config libvulkan1 mesa-vulkan-drivers fonts-noto-core fonts-dejavu-core fonts-liberation
git clone -q --depth 1 https://github.com/anomalyco/bloodshot.git /tmp/bloodshot
curl -fsSL --retry 3 -o /tmp/wgpu.zip https://github.com/gfx-rs/wgpu-native/releases/download/v29.0.1.1/wgpu-linux-x86_64-release.zip
echo '95a4d90c071005a98d03eab348beaa6b07e16eb00d1dcdb9f8348f75eb97ec5a  /tmp/wgpu.zip' | sha256sum -c -
unzip -q /tmp/wgpu.zip 'include/webgpu/*' 'lib/*' -d /tmp/wgpu
curl -fsSL --retry 3 -o /tmp/ff.tar.xz https://github.com/FFmpeg-Builds/FFmpeg-Builds/releases/download/autobuild-2026-11-30-12-45/ffmpeg-n8.1.3-1018-g945159fc5b-linux64-gpl-shared-8.1.tar.xz
echo 'e74164b65c9ea1487ace76af2c1ff7b3b1476bd4d62bd584b0fd986e0a8f3222  /tmp/ff.tar.xz' | sha256sum -c -
mkdir -p /tmp/ff && tar -xJf /tmp/ff.tar.xz -C /tmp/ff --strip-components=1 --wildcards '*/include/*' '*/lib/*.so*' '*/bin/ffmpeg' '*/bin/ffprobe'
sudo cp -a /tmp/ff/include/. /tmp/wgpu/include/. /usr/local/include/
sudo cp -a /tmp/ff/lib/lib*.so* /tmp/wgpu/lib/libwgpu_native.* /usr/local/lib/
sudo ldconfig
cd /tmp/bloodshot
bash scripts/install-toolchain.sh
tc=$(ls -d .toolchain/blood-*)
mkdir -m 700 -p /tmp/blood-cache
export BLOOD_BIN="/tmp/bloodshot/$tc/bin/blood" BLOOD_STD_STORE="/tmp/bloodshot/$tc/bin/std-store" BLOOD_CACHE_DIR=/tmp/blood-cache WGPU_HOME=/tmp/wgpu CC=clang-20 BLOOD_CC=clang-20
cp "$GITHUB_WORKSPACE/veo/bloodshot/zad_ad.blood" src/examples/flagship/zad_ad.blood
./scripts/bloodshot build zad_ad
test -x target/zad_ad
