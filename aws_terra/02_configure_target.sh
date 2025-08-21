#!/bin/bash
set -e

echo "--- Starting SPDK NVMe-oF Target configuration ---"

cd /home/ubuntu/spdk

echo "[STEP 1/6] Starting spdk_tgt application..."
# Ensure no old process is running
sudo pkill spdk_tgt || true
sleep 2
sudo build/bin/spdk_tgt &
sleep 5 # Wait for application to start

echo "[STEP 2/6] Creating TCP transport..."
sudo scripts/rpc.py nvmf_create_transport -t TCP -u 8192
sleep 5

echo "[STEP 3/6] Identifying NVMe drive and creating bdev..."
# Find the first available NVMe PCIe address
PCI_ADDR=$(sudo scripts/setup.sh status | grep -o '[0-9a-f:]*:[0-9a-f][0-9a-f]\\.[0-9a-f]' | head -n 1)
if [ -z "$PCI_ADDR" ]; then
    echo "ERROR: No NVMe drive found for SPDK."
    exit 1
fi
echo "Found NVMe drive at PCIe address: $PCI_ADDR"
sudo scripts/rpc.py bdev_nvme_attach_controller -b Nvme0n1 -t PCIe -a $PCI_ADDR

echo "[STEP 4/6] Creating NVMe-oF Subsystem..."
NQN="nqn.2025-08.io.spdk:cnode1"
sudo scripts/rpc.py nvmf_create_subsystem $NQN -a -s SPDK0001

echo "[STEP 5/6] Adding Namespace to the Subsystem..."
sudo scripts/rpc.py nvmf_subsystem_add_ns $NQN Nvme0n1

echo "[STEP 6/6] Creating TCP Listener..."
PRIVATE_IP=$(hostname -I | awk '{print $1}')
sudo scripts/rpc.py nvmf_subsystem_add_listener $NQN -t tcp -a $PRIVATE_IP -s 4420

echo "--- SCRIPT 02_configure_target.sh COMPLETED SUCCESSFULLY ---"
echo "Target is now running and listening on $PRIVATE_IP:4420"