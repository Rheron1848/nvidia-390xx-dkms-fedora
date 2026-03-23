#!/bin/bash
# 03-userspace.sh - 安装用户态组件并配置开机加载
set -e

BUILD_DIR="${1:-/tmp/nvidia-390xx-build}"
SRC_NAME="NVIDIA-Linux-x86_64-390.157"
SCRIPT_DIR="$(cd "$(dirname "$0")/.." && pwd)"

cd "$BUILD_DIR"

if [ ! -f "${SRC_NAME}.run" ]; then
  echo "错误：找不到 ${SRC_NAME}.run"
  exit 1
fi

echo "[1/4] 安装用户态组件（libGL、nvidia-smi 等）..."
# --no-x-check：不需要退出桌面环境
# --no-kernel-module：内核模块已由 DKMS 处理
sudo sh "${SRC_NAME}.run" \
  --no-kernel-module \
  --no-nouveau-check \
  --no-cc-version-check \
  --no-x-check \
  --silent

echo "[2/4] 修复 .run 安装器破坏的 Xorg GLX..."
# .run 安装器会将 libglx.so 替换为 NVIDIA 版，删除 libglamoregl.so
# 必须 reinstall 恢复 GLVND 分发版本
sudo dnf reinstall -y xorg-x11-server-Xorg

echo "[3/4] 配置开机加载..."
sudo cp "$SCRIPT_DIR/config/modprobe.d/blacklist-nouveau.conf" /etc/modprobe.d/
sudo cp "$SCRIPT_DIR/config/modprobe.d/nvidia-drm.conf"        /etc/modprobe.d/
sudo cp "$SCRIPT_DIR/config/dracut.conf.d/10-nvidia.conf"      /etc/dracut.conf.d/

echo "[4/4] 重建 initramfs..."
sudo dracut --force

echo ""
echo "✓ 安装完成，请重启系统"
echo "  重启后验证："
echo "    lsmod | grep nvidia"
echo "    nvidia-smi"
echo "    glxinfo | grep 'OpenGL renderer'"
