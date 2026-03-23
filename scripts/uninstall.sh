#!/bin/bash
# uninstall.sh - 完整卸载 nvidia 390.xx 驱动
set -e

echo "[1/4] 移除 DKMS 模块..."
sudo dkms remove nvidia/390.157 --all 2>/dev/null || echo "  DKMS 模块不存在，跳过"
sudo rm -rf /usr/src/nvidia-390.157

echo "[2/4] 移除配置文件..."
sudo rm -f /etc/modprobe.d/blacklist-nouveau.conf
sudo rm -f /etc/modprobe.d/nvidia-drm.conf
sudo rm -f /etc/dracut.conf.d/10-nvidia.conf
sudo rm -f /etc/X11/xorg.conf.d/10-optimus-prime.conf

echo "[3/4] 恢复 nouveau..."
# 若有 Xorg GLX 需要修复
sudo dnf reinstall -y xorg-x11-server-Xorg 2>/dev/null || true

echo "[4/4] 重建 initramfs..."
sudo dracut --force

echo ""
echo "✓ 卸载完成，请重启系统"
echo "  重启后 nouveau 将接管显卡"
