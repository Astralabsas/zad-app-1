# Runs on a Kaggle GPU box: installs what Bloodshot's Linux CI installs, builds the Zad ad, saves stills and the MP4.
# Every step logs to /kaggle/working/run.log; a failed step stops the run but the log and any output still come back.
import os, subprocess, sys

OUT = "/kaggle/working"
FILM = r'''@@FILM@@'''
LOG = open(f"{OUT}/run.log", "w")


def sh(title, cmd, timeout=3600):
    LOG.write(f"\n===== {title}\n"); LOG.flush()
    print("=====", title, flush=True)
    r = subprocess.run(["bash", "-euo", "pipefail", "-c", cmd], stdout=LOG, stderr=subprocess.STDOUT, timeout=timeout, cwd=os.environ.get("BS", "/tmp"))
    LOG.write(f"===== {title}: EXIT={r.returncode}\n"); LOG.flush()
    return r.returncode == 0


def need(title, cmd, timeout=3600):
    if not sh(title, cmd, timeout):
        print("FAILED:", title, flush=True)
        sys.exit(0)  # exit clean so Kaggle keeps the log for download


os.environ.update(DEBIAN_FRONTEND="noninteractive", CC="clang-20", BLOOD_CC="clang-20", BS="/tmp")
need("os", "cat /etc/os-release; nproc; free -g; nvidia-smi || true; df -h /tmp", 60)
need("apt", """
S=$(command -v sudo || true)
$S apt-get update -qq
$S apt-get install -y -qq --no-install-recommends wget gnupg lsb-release software-properties-common ca-certificates curl unzip xz-utils rsync git \
  zlib1g-dev libfribidi-dev libfreetype-dev libharfbuzz-dev libfontconfig-dev libpng-dev libcairo2-dev libexif-dev libglu1-mesa-dev libicu-dev \
  libwayland-dev libxcb1-dev libxkbcommon-dev util-linux pkg-config libvulkan1 mesa-vulkan-drivers \
  fonts-noto-core fonts-dejavu-core fonts-liberation
if ! command -v clang-20; then wget -qO /tmp/llvm.sh https://apt.llvm.org/llvm.sh && $S bash /tmp/llvm.sh 20; fi
clang-20 --version | head -1
""", 1800)
need("clone", "git clone -q --depth 1 https://github.com/anomalyco/bloodshot.git /tmp/bloodshot && git -C /tmp/bloodshot log -1 --format='%H %cs'", 600)
os.environ["BS"] = "/tmp/bloodshot"
need("wgpu + ffmpeg 8.1 (pinned like Bloodshot CI)", """
S=$(command -v sudo || true)
curl -fsSL --retry 3 -o /tmp/wgpu.zip https://github.com/gfx-rs/wgpu-native/releases/download/v29.0.1.1/wgpu-linux-x86_64-release.zip
echo '95a4d90c071005a98d03eab348beaa6b07e16eb00d1dcdb9f8348f75eb97ec5a  /tmp/wgpu.zip' | sha256sum -c -
unzip -q /tmp/wgpu.zip 'include/webgpu/*' 'lib/*' -d /tmp/wgpu
curl -fsSL --retry 3 -o /tmp/ff.tar.xz https://github.com/FFmpeg-Builds/FFmpeg-Builds/releases/download/autobuild-2026-11-30-12-45/ffmpeg-n8.1.3-1018-g945159fc5b-linux64-gpl-shared-8.1.tar.xz
echo 'e74164b65c9ea1487ace76af2c1ff7b3b1476bd4d62bd584b0fd986e0a8f3222  /tmp/ff.tar.xz' | sha256sum -c -
mkdir -p /tmp/ff && tar -xJf /tmp/ff.tar.xz -C /tmp/ff --strip-components=1 --wildcards '*/include/*' '*/lib/*.so*' '*/bin/ffmpeg' '*/bin/ffprobe'
$S cp -a /tmp/ff/include/. /tmp/wgpu/include/. /usr/local/include/
$S cp -a /tmp/ff/lib/lib*.so* /tmp/wgpu/lib/libwgpu_native.* /usr/local/lib/
$S cp -a /tmp/ff/bin/ffmpeg /tmp/ff/bin/ffprobe /usr/local/bin/
$S ldconfig; ffmpeg -version | head -1
""", 1200)
need("blood toolchain", "bash scripts/install-toolchain.sh && ls .toolchain", 1200)
tc = next(d for d in os.listdir("/tmp/bloodshot/.toolchain") if d.startswith("blood-"))
os.makedirs("/tmp/blood-cache", mode=0o700, exist_ok=True)
os.environ.update(BLOOD_BIN=f"/tmp/bloodshot/.toolchain/{tc}/bin/blood", BLOOD_STD_STORE=f"/tmp/bloodshot/.toolchain/{tc}/bin/std-store",
                  BLOOD_CACHE_DIR="/tmp/blood-cache", WGPU_HOME="/tmp/wgpu", BLOODSHOT_GPU_INFO="1")
open("/tmp/bloodshot/src/examples/flagship/zad_ad.blood", "w").write(FILM)

if not sh("build + verify zad_ad (CPU check of every frame)", "./scripts/bloodshot verify zad_ad", 3600):
    # Tell apart a broken film from a broken box: the stock example must build on a good box.
    sh("control: verify copper_relay", "./scripts/bloodshot verify copper_relay", 3600)
    sys.exit(0)
sh("stills at the beats", f"mkdir -p {OUT}/stills && ./target/zad_ad --stills {OUT}/stills --at f60,f240,f300,f354,f420,f480,f540,f590 --json", 3600)
sh("render 1080p60 with sound", f"BLOODSHOT_SPP=16 ./scripts/bloodshot render zad_ad {OUT}/zad_ad.mp4", 4 * 3600)
sh("result", f"ls -la {OUT} {OUT}/stills; ffprobe -hide_banner {OUT}/zad_ad.mp4 || true", 60)
