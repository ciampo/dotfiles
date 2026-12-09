#!/bin/bash
# Flushes the macOS DNS cache (asks for your Mac password). Alias: flushdns
set -euo pipefail
sudo dscacheutil -flushcache
sudo killall -HUP mDNSResponder
echo "DNS cache flushed."
