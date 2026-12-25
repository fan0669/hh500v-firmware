#!/bin/sh
# Watch the SDX55 module and turn "the module fell off PCIe" into a clean reset
# instead of a hung box.
#
# Evidence from the 2026-11-07 RAM dumps (EBICS0.BIN):
#   pcieport 0000:00:00.0: AER: Corrected error message received from 0000:00:00.0
#   pcieport 0000:00:00.0:   device [17cb:1002] error status/mask=00000001/0000e000
#   pcieport 0000:00:00.0:    [ 0] RxEr
#   usb 3-1: USB disconnect, device number 2
#   mhi-pci-generic 0000:01:00.0: Unable to change power state from D3hot to D0
# After that the kernel stops printing: something touches the vanished endpoint
# and hangs, qcom_wdt resets the SoC 30 s later and U-Boot decides the boot
# failed, so it dumps RAM over TFTP and waits for a WPS rescue.
#
# This guard panics as soon as the endpoint disappears, which makes qcom_wdt do
# the reset immediately and the box comes back by itself in ~2 minutes.
set -u

PCI=/sys/bus/pci/devices/0000:01:00.0
USB=/sys/bus/usb/devices/3-1
SHUTDOWN=/tmp/hh500v-shutting-down
seen_pci=0
seen_usb=0

say() { logger -t hh500v-guard "$*"; }

# Give the module time to enumerate on a cold boot before we start judging.
sleep 60

while :; do
	if [ -e "$SHUTDOWN" ]; then
		exit 0
	fi

	if [ -d "$PCI" ]; then
		seen_pci=1
	elif [ "$seen_pci" = 1 ]; then
		say "modem PCIe endpoint 0000:01:00.0 vanished - resetting the SoC"
		sync
		sleep 1
		echo 0 >/proc/sys/kernel/panic 2>/dev/null
		echo 1 >/proc/sys/kernel/sysrq 2>/dev/null
		echo c >/proc/sysrq-trigger 2>/dev/null
		sleep 60
	fi

	if [ -d "$USB" ]; then
		seen_usb=1
	elif [ "$seen_usb" = 1 ]; then
		say "modem USB device 3-1 vanished - resetting the SoC"
		sync
		sleep 1
		echo 0 >/proc/sys/kernel/panic 2>/dev/null
		echo 1 >/proc/sys/kernel/sysrq 2>/dev/null
		echo c >/proc/sysrq-trigger 2>/dev/null
		sleep 60
	fi

	sleep 5
done
