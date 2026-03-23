#!/bin/bash
# 01-download.sh - 下载驱动包和 AUR 补丁
# 需要代理（NVIDIA 服务器对直连 curl 返回 403）
set -e

BUILD_DIR="${1:-/tmp/nvidia-390xx-build}"
mkdir -p "$BUILD_DIR/patches"
cd "$BUILD_DIR"

echo "[1/2] 下载 NVIDIA 390.157 驱动包..."
echo "      需要代理，确认 https_proxy 已设置（如 Clash Verge: export https_proxy=http://127.0.0.1:7890）"

curl -L --progress-bar \
  "https://us.download.nvidia.com/XFree86/Linux-x86_64/390.157/NVIDIA-Linux-x86_64-390.157.run" \
  -o NVIDIA-Linux-x86_64-390.157.run

echo "[2/2] 下载 AUR nvidia-390xx-utils 补丁（共 17 个，累积应用，顺序不可变）..."
BASE="https://aur.archlinux.org/cgit/aur.git/plain"
REPO="?h=nvidia-390xx-utils"

PATCHES=(
  "kernel-4.16+-memory-encryption.patch"
  "gcc-14.patch"
  "gcc-15.patch"
  "kernel-6.2.patch"
  "kernel-6.3.patch"
  "kernel-6.4.patch"
  "kernel-6.5.patch"
  "kernel-6.6.patch"
  "kernel-6.8.patch"
  "kernel-6.10.patch"
  "kernel-6.12.patch"
  "kernel-6.13.patch"
  "kernel-6.14.patch"
  "kernel-6.15.patch"
  "kernel-6.17.patch"
  "kernel-6.18-nv_workqueue_flush.patch"
  "kernel-6.19.patch"
)

for p in "${PATCHES[@]}"; do
  echo "  → $p"
  curl -sL "${BASE}/${p}${REPO}" -o "patches/$p"
done

echo ""
echo "✓ 下载完成，文件位于 $BUILD_DIR"
echo "  下一步：bash scripts/02-patch-and-dkms.sh $BUILD_DIR"
