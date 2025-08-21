#!/bin/bash
set -e

echo "--- Starting SPDK environment setup ---"
date

echo "[STEP 1/8] Waiting for apt locks to be released..."
while sudo fuser /var/lib/dpkg/lock-frontend >/dev/null 2>&1 || sudo fuser /var/lib/apt/lists/lock >/dev/null 2>&1; do
   echo "Waiting for other apt-get processes to finish..."
   sleep 5
done

echo "[STEP 2/8] Updating system and installing OS dependencies..."
sudo apt-get update -y
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y \
    git build-essential uuid-dev libncurses5-dev libncursesw5-dev \
    libaio-dev libssl-dev libjson-c-dev libcmocka-dev \
    liburing-dev python3 python3-pip ninja-build meson make \
    pkg-config libfuse3-dev libnuma-dev libcunit1-dev

echo "[STEP 3/8] Installing extra kernel modules for vfio-pci..."
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y "linux-modules-extra-$(uname -r)"

echo "[STEP 4/8] Loading vfio-pci kernel module..."
sudo modprobe vfio-pci

echo "[STEP 5/8] Installing Python dependency (pyelftools)..."
sudo pip3 install pyelftools

echo "[STEP 6/8] Cloning SPDK repository and setting permissions..."
cd /home/ubuntu
if [ ! -d "spdk" ]; then
  git clone https://github.com/spdk/spdk.git
fi
sudo git config --global --add safe.directory /home/ubuntu/spdk

cd spdk
echo "Updating SPDK submodules..."
git submodule update --init

echo "[STEP 7/8] Configuring and Compiling SPDK (skipping unit tests)..."
./configure --disable-unit-tests
make -j $(nproc)


echo "[STEP 8/8] Binding drivers with setup.sh..."
sudo HUGEMEM=4096 scripts/setup.sh
sudo chown -R ubuntu:ubuntu /home/ubuntu/spdk

echo "--- SCRIPT 01_install_spdk.sh COMPLETED SUCCESSFULLY ---"