#!/bin/sh
set -eu

sudo apt-get update
sudo apt-get install -y \
    build-essential bc bison flex pkg-config libelf-dev libssl-dev \
    curl xz-utils cpio busybox-static grub-efi-amd64-bin dosfstools gdisk \
    util-linux mtools e2fsprogs libdrm-dev libsqlite3-dev libexpat1-dev zlib1g-dev file
