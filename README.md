# nvidia-390xx-dkms-fedora

> ⚠️ **This project was completed with AI assistance (Claude by Anthropic).**
>
> ⚠️ **本项目由 AI 辅助完成（Claude，by Anthropic）。**

---

Install NVIDIA 390.xx (legacy Fermi driver) on Fedora 43 + kernel 6.19 via DKMS,
using community patches from the AUR `nvidia-390xx-utils` package.

在 Fedora 43 + kernel 6.19 上通过 DKMS 安装 NVIDIA 390.xx（Fermi 架构 legacy 驱动），
使用来自 AUR `nvidia-390xx-utils` 的社区补丁。

**Tested on / 测试机型**：ThinkPad T530（NVIDIA NVS 5400M，GF108M，Fermi 架构）

**Companion repo / 配套仓库**：[nvidia-prime-fedora](https://github.com/Rheron1848/nvidia-prime-fedora) — Reverse PRIME GPU switching

---

## Background / 背景

RPMFusion for Fedora 43 only provides the 580.xx driver, which dropped support for Fermi GPUs (GF1xx) since 390.xx.
The community-maintained AUR package `nvidia-390xx-utils` provides 17 cumulative patches to make 390.157 compile on kernel 6.19+.

RPMFusion 在 Fedora 43 上只提供 580.xx 驱动，而 Fermi 架构（GF1xx）从 390.xx 起已不被支持。
社区维护的 AUR 包 `nvidia-390xx-utils` 提供了 17 个累积补丁，使 390.157 能在 kernel 6.19+ 上编译。

**Patch source / 补丁来源**：https://aur.archlinux.org/packages/nvidia-390xx-utils (maintained by jonathon/vnctdj)

---

## How It Works / 工作原理

```
NVIDIA-Linux-x86_64-390.157.run
        ↓ --extract-only
   kernel/ source directory
        ↓ apply 17 patches in order (cumulative, order matters!)
   patched source
        ↓ cp → /usr/src/nvidia-390.157/
   DKMS manages kernel module
        ↓ dkms build + install
   nvidia.ko, nvidia-drm.ko, nvidia-modeset.ko, nvidia-uvm.ko
        ↓ .run --no-kernel-module
   userspace components (nvidia-smi, libGL, etc.)
        ↓ blacklist nouveau + dracut --force
   reboot → driver active
```

---

## Prerequisites / 前提条件

```bash
sudo dnf install dkms kernel-devel gcc make
# Remove conflicting drivers / 卸载冲突驱动
sudo dnf remove akmod-nvidia xorg-x11-drv-nvidia* nvidia-modprobe nvidia-settings
```

A proxy is required to download the `.run` file from NVIDIA's servers (direct curl returns 403).

下载 `.run` 文件需要代理（NVIDIA 服务器对直连 curl 返回 403）。

```bash
export https_proxy=http://127.0.0.1:7890   # Clash Verge / 根据实际修改
```

---

## Installation / 安装

```bash
git clone https://github.com/Rheron1848/nvidia-390xx-dkms-fedora.git
cd nvidia-390xx-dkms-fedora

# Step 1: Download driver + patches / 下载驱动包和补丁
bash scripts/01-download.sh

# Step 2: Patch + DKMS build / 打补丁 + DKMS 编译
bash scripts/02-patch-and-dkms.sh

# Step 3: Userspace + boot config / 用户态组件 + 开机配置
bash scripts/03-userspace.sh

# Reboot / 重启
sudo reboot
```

---

## Verification / 验证

```bash
# Kernel modules loaded / 内核模块已加载
lsmod | grep nvidia

# GPU info / GPU 信息
nvidia-smi

# DKMS status / DKMS 状态
dkms status

# OpenGL renderer (should be Intel Mesa on internal display)
# OpenGL 渲染器（内屏应为 Intel Mesa）
glxinfo | grep "OpenGL renderer"
```

---

## File Structure / 目录结构

```
scripts/
├── 01-download.sh          # Download .run + AUR patches / 下载驱动包和补丁
├── 02-patch-and-dkms.sh    # Patch source + DKMS build/install / 打补丁 + DKMS 编译
├── 03-userspace.sh         # Userspace install + boot config / 用户态安装 + 开机配置
└── uninstall.sh            # Full removal / 完整卸载

config/
├── dkms.conf               # DKMS build config / DKMS 构建配置
├── modprobe.d/
│   ├── blacklist-nouveau.conf
│   └── nvidia-drm.conf     # modeset=1
└── dracut.conf.d/
    └── 10-nvidia.conf
```

---

## Key Technical Notes / 关键技术细节

**Why all 17 patches must be applied in order / 为何必须按顺序应用全部 17 个补丁**

The patches are cumulative. `kernel-6.15.patch` is the most critical — it replaces all `EXTRA_CFLAGS`
with `ccflags-y` throughout `kernel/Kbuild`. Kernel 6.15+ removed automatic mapping from `EXTRA_CFLAGS`
to `ccflags-y` for out-of-tree modules. Skipping any earlier patch causes later patches to fail to apply.

补丁是累积的。`kernel-6.15.patch` 最为关键——它将 `kernel/Kbuild` 中所有 `EXTRA_CFLAGS` 替换为 `ccflags-y`。
内核 6.15+ 移除了对外部模块 `EXTRA_CFLAGS` 的自动兼容映射。跳过任何早期补丁都会导致后续补丁无法应用。

**Why `'make'` must be quoted in dkms.conf / 为何 dkms.conf 中 `make` 必须带引号**

DKMS 3.x injects `KERNELRELEASE=...` into the make command line. The nvidia Makefile uses this to detect
whether it's in the second build phase, where `$(src)` becomes empty and all include paths break.
Quoting `'make'` prevents DKMS from injecting `KERNELRELEASE`.

DKMS 3.x 会向 make 命令行注入 `KERNELRELEASE=...`。nvidia Makefile 用此判断是否进入二阶段构建，
此时 `$(src)` 为空导致所有头文件路径失效。`'make'` 加引号可阻止 DKMS 注入 `KERNELRELEASE`。

**Why reinstall xorg-x11-server-Xorg / 为何需要重新安装 xorg-x11-server-Xorg**

The `.run` installer replaces `/usr/lib64/xorg/modules/extensions/libglx.so` (the GLVND dispatch layer)
with NVIDIA's version, and deletes `libglamoregl.so`. This causes `glxinfo` to crash with
`stack smashing detected` on modern glibc. `dnf reinstall` restores the correct GLVND version.

`.run` 安装器会将 `libglx.so`（GLVND 分发层）替换为 NVIDIA 版，并删除 `libglamoregl.so`。
这导致 `glxinfo` 在现代 glibc 上崩溃（`stack smashing detected`）。`dnf reinstall` 可恢复正确的 GLVND 版本。

---

## Uninstall / 卸载

```bash
bash scripts/uninstall.sh
sudo reboot
```

---

## Known Limitations / 已知限制

### Suspend / Resume is NOT supported / 挂起/唤醒不可用

**Confirmed via testing and official NVIDIA documentation.**

**已通过实测和 NVIDIA 官方文档确认。**

The 390.157 legacy driver **does not implement** the `/proc/driver/nvidia/suspend` procfs interface.
This interface was introduced in driver **435.xx** and is required for reliable S3/s2idle suspend/resume.

390.157 legacy 驱动**未实现** `/proc/driver/nvidia/suspend` procfs 接口。
该接口从驱动 **435.xx** 起引入，是 S3/s2idle 挂起/唤醒可靠工作的必要条件。

```bash
# Verify: this file will NOT exist with 390.157
# 验证：390.157 下该文件不存在
ls /proc/driver/nvidia/suspend   # → No such file or directory
```

**What this means / 影响：**

| Feature | 390.157 | 470+ / 515+ |
|---------|---------|-------------|
| `/proc/driver/nvidia/suspend` | ❌ Not available | ✅ Available |
| `NVreg_PreserveVideoMemoryAllocations=1` | ❌ Unsupported | ✅ Supported |
| `nvidia-suspend.service` | ❌ Not included | ✅ Included |
| S3 (deep) suspend/resume | ❌ Freezes on wake | ✅ Works |
| s2idle suspend/resume | ❌ Freezes on wake | ✅ Works |

**Why Linux Mint works but Fedora 43 doesn't / 为何 Mint 正常而 Fedora 43 不行：**

Linux Mint 21.x uses kernel **5.15 LTS** where suspend paths haven't changed enough to expose this bug.
Fedora 43 uses kernel **6.19** where the DRM/suspend interface has diverged significantly from what 390.157 expects.

Linux Mint 21.x 使用 kernel **5.15 LTS**，挂起路径变化不足以触发此问题。
Fedora 43 使用 kernel **6.19**，DRM/挂起接口已与 390.157 的预期大幅偏离。

**Workarounds / 临时方案：**

- Stop SDDM before suspend (disruptive, kills graphical session)
- Use Intel HD output only and disable nvidia entirely
- Downgrade to an older kernel (6.8 or earlier)

- 挂起前停止 SDDM（会中断图形会话）
- 仅使用 Intel 核显输出，完全禁用 nvidia
- 降级到旧内核（6.8 或更早）

> **Reference / 参考：** [NVIDIA Power Management README (435+)](https://download.nvidia.com/XFree86/Linux-x86_64/435.17/README/powermanagement.html)

---

## Troubleshooting / 常见问题

| Symptom / 症状 | Cause / 原因 | Fix / 修复 |
|----------------|-------------|------------|
| `nv-misc.h: No such file` | Patches not applied in order | Re-apply all 17 patches from scratch |
| `Makefile:19: /Kbuild: No such file` | DKMS injecting KERNELRELEASE | Ensure `'make'` is quoted in dkms.conf |
| `glxinfo` crashes with stack smash | `.run` replaced libglx.so | `sudo dnf reinstall xorg-x11-server-Xorg` |
| `dkms build` fails: wrong location | BUILT_MODULE_LOCATION wrong | Set `BUILT_MODULE_LOCATION[n]="."` |
| `glxinfo`: unable to open display | No DISPLAY set (e.g. over SSH) | Run `DISPLAY=:0 glxinfo` |
| Suspend/resume freezes | 390.157 missing procfs suspend interface | See Known Limitations above |
| Chrome GPU process crashes (SIGABRT) | nvidia Vulkan ICD incompatible with vulkan-loader 1.4.x, causes stack overflow in `_dlerror_run` | `sudo mv /etc/vulkan/icd.d/nvidia_icd.json /etc/vulkan/icd.d/nvidia_icd.json.disabled` — Chrome falls back to llvmpipe software Vulkan, no restart needed |
| Chrome GPU 进程崩溃（SIGABRT） | nvidia Vulkan ICD（api_version 1.0.65）与 vulkan-loader 1.4.x 不兼容，dlopen 时破坏栈帧 | 禁用 nvidia ICD：`sudo mv /etc/vulkan/icd.d/nvidia_icd.json /etc/vulkan/icd.d/nvidia_icd.json.disabled`，Chrome 回退至 llvmpipe 软件渲染 |

---

## References / 参考资料

- AUR nvidia-390xx-utils: https://aur.archlinux.org/packages/nvidia-390xx-utils  (My gratitude to the maintainers and followers of this repository, especially to jonathon.)
- NVIDIA 390.157 release: https://www.nvidia.com/en-us/drivers/unix/legacy-gpu/
- ArchWiki NVIDIA: https://wiki.archlinux.org/title/NVIDIA
- Companion repo: [nvidia-prime-fedora](https://github.com/Rheron1848/nvidia-prime-fedora)
