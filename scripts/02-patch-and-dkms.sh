#!/bin/bash
# 02-patch-and-dkms.sh - 解压、打补丁、注册 DKMS 并编译
set -e

BUILD_DIR="${1:-/tmp/nvidia-390xx-build}"
SRC_NAME="NVIDIA-Linux-x86_64-390.157"
VERSION="390.157"

cd "$BUILD_DIR"

if [ ! -f "${SRC_NAME}.run" ]; then
  echo "错误：找不到 ${SRC_NAME}.run，请先运行 01-download.sh"
  exit 1
fi

echo "[1/5] 解压驱动包..."
# 若目录已存在先清掉（需要先赋写权限）
if [ -d "$SRC_NAME" ]; then
  chmod -R u+w "$SRC_NAME"
  rm -rf "$SRC_NAME"
fi
sh "${SRC_NAME}.run" --extract-only --target "$SRC_NAME"

echo "[2/5] 按顺序应用 17 个补丁（累积，顺序不可变）..."
cd "$SRC_NAME"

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
  "kernel-6.15.patch"   # 关键：将 EXTRA_CFLAGS 全部替换为 ccflags-y
  "kernel-6.17.patch"
  "kernel-6.18-nv_workqueue_flush.patch"
  "kernel-6.19.patch"
)

for p in "${PATCHES[@]}"; do
  echo "  → $p"
  patch -Np1 -i "../patches/$p"
done

# 验证 EXTRA_CFLAGS 已全部替换
count=$(grep -c "EXTRA_CFLAGS" kernel/Kbuild 2>/dev/null || echo 0)
if [ "$count" -gt 0 ]; then
  echo "警告：kernel/Kbuild 中仍有 $count 处 EXTRA_CFLAGS，补丁可能未正确应用"
else
  echo "  ✓ EXTRA_CFLAGS 验证通过（已全部替换为 ccflags-y）"
fi

echo "[3/5] 复制内核源码到 DKMS 目录..."
sudo mkdir -p /usr/src/nvidia-${VERSION}
sudo cp -r kernel/. /usr/src/nvidia-${VERSION}/

echo "[4/5] 写入 dkms.conf..."
SCRIPT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
sudo cp "$SCRIPT_DIR/config/dkms.conf" /usr/src/nvidia-${VERSION}/dkms.conf

echo "[5/5] 注册、编译、安装 DKMS 模块..."
sudo dkms remove nvidia/${VERSION} --all 2>/dev/null || true
sudo dkms add     -m nvidia -v ${VERSION}
sudo dkms build   -m nvidia -v ${VERSION}
sudo dkms install -m nvidia -v ${VERSION}

echo ""
echo "✓ DKMS 编译安装完成"
sudo dkms status | grep nvidia
echo "  下一步：bash scripts/03-userspace.sh $BUILD_DIR"
