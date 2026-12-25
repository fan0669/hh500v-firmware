# HH500V 固件改动说明（BTF / dae + 当前系统补丁）

基于 `fan0669/hh500v-firmware`（main, fbdfcf8470）的 build.yml，做最小改动：

## 1. configs/hh500v-24.10.config — 打开内核 BTF

在原 device 行后新增：

```
CONFIG_KERNEL_DEBUG_INFO=y
# CONFIG_KERNEL_DEBUG_INFO_REDUCED is not set
CONFIG_KERNEL_DEBUG_INFO_BTF=y
CONFIG_KERNEL_KPROBES=y
CONFIG_KERNEL_KPROBE_EVENTS=y
CONFIG_KERNEL_BPF_EVENTS=y
CONFIG_KERNEL_BPF_STREAM_PARSER=y
CONFIG_KERNEL_XDP_SOCKETS=y
CONFIG_KERNEL_CGROUPS=y
CONFIG_KERNEL_CGROUP_BPF=y
```

说明：`daed` / `dae` 的 Makefile 里写死了 `depends on KERNEL_DEBUG_INFO_BTF`，
上次没编进去就是因为内核没开 BTF（`make defconfig` 时 daed 被静默丢掉）。
开 BTF 后 `make defconfig` 应保留 `CONFIG_PACKAGE_daed=y`。

## 2. .github/workflows/build.yml

- 「Custom packages」之后新增步骤 **Files overlay (HH500V custom files)**：
  把仓库根目录的 `files/` 复制到 `openwrt/files/`，并给脚本补回可执行位
  （GitHub 网页上传会丢权限）。
- 「Configure」步骤新增断言：BTF / KPROBES / BPF_EVENTS 必须为 y、
  `DEBUG_INFO_REDUCED` 不能为 y、`CONFIG_PACKAGE_daed=y` 与
  `CONFIG_PACKAGE_luci-app-daed=y` 必须在 `.config` 里，否则直接失败退出
  （避免又编出一个没有 daed 的固件）。

## 3. files/ — 当前路由器上的自定义文件（覆盖层）

从路由器打包带出来的、不在 opkg 包里的文件（约 80 个）：

- `/etc/init.d/{hh500v-*, qmodem-smsd, ubus-at-daemon, sms_forwarder, my_new_sms}` 等
- `/usr/bin/{hh500v-*, led-hh500v.sh, wan-watchdog.sh}`，`/usr/share/...` 补丁过的
  3ginfo / qmodem / modemband / luci 文件
- `/sbin/reboot`（panic-watchdog 重启）、`/lib/preinit/{91,99}_modem_*`、
  `/etc/hotplug.d/...`、`/etc/modules.d`、`/etc/modprobe.d`、`/etc/rc.local`
- 新增 `files/etc/uci-defaults/99-hh500v-enable`：sysupgrade 后重新 enable
  这些服务（rc.d 链接不在 tar 里）

**没有带**：
- 含 IMEI/IMSI 等隐私字段的：`hh500v-imei-cmds`、`hh500v-cells.txt`、
  `hh500v-zswitch.log`、`hh500v-imei-scan.sh`；
- 运行期状态/标志文件（新固件会自己生成）：`hh500v-at-port-disabled`、
  `hh500v-band-pushed`、`hh500v-coldboot-noreboot`、`hh500v-modem-cfg`、
  `hh500v-netmode-pushed`、`hh500v-sms-hashes`；
- `3ginfo.sh` 里硬编码的 IMEI 改成运行时读 `/etc/hh500v-imei`。

## 4. 怎么用

1. 把本目录整个推到 `fan0669/hh500v-firmware` 的 main（或新开分支再合并）。
2. GitHub → Actions → `Build HH500V ImmortalWrt (24.10.6, ported)` → Run workflow。
3. 下载 artifact `hh500v-2410-port`，里面是 `*sysupgrade.bin`。
4. 刷入后验证：
   - `ls /sys/kernel/btf/vmlinux` 存在
   - `service daed status` 运行中，`luci-app-daed` 页面可用
   - `ls /etc/rc.d | grep hh500v` 有 S 链接（909-defaults 已执行）
