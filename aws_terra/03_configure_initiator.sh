#!/bin/bash
set -e

# --- Script Start ---

TARGET_IP=$1

sudo apt-get install jq

# Check if the target IP address was provided
if [ -z "$TARGET_IP" ]; then
    echo "ERROR: Missing argument. Please provide the Target's private IP address."
    echo "Usage: $0 <target_private_ip>"
    exit 1
fi

# Check if jq is installed, as it's required for parsing JSON output
if ! command -v jq &> /dev/null; then
    echo "ERROR: 'jq' command could not be found. Please install it first."
    echo "On Debian/Ubuntu: sudo apt-get install jq"
    exit 1
fi

echo "--- Starting SPDK NVMe-oF Initiator configuration ---"
echo "Target IP: $TARGET_IP"

# Change to the SPDK source directory
cd /home/ubuntu/spdk

echo "[STEP 0/4] Starting spdk_tgt application..."
# Ensure no old process is running
sudo pkill spdk_tgt || true
sleep 2
sudo build/bin/spdk_tgt &
sleep 5 # Wait for application to start

# Step 1: Start the discovery process
echo "[STEP 1/4] Starting discovery process..."
sudo scripts/rpc.py bdev_nvme_start_discovery -b discovery0 -t tcp -a "$TARGET_IP" -s 4420

# Step 2: Get discovery results and dynamically parse the first NQN
echo "[STEP 2/4] Getting discovery results and parsing NQN..."
# Use jq to parse the JSON output and get the 'subnqn' from the first entry
DISCOVERED_NQN=$(sudo scripts/rpc.py bdev_nvme_get_discovery_info | jq -r '.[0].subnqn')

# Check if an NQN was successfully discovered
if [ -z "$DISCOVERED_NQN" ] || [ "$DISCOVERED_NQN" == "null" ]; then
    echo "ERROR: Failed to discover any NQNs from the target at $TARGET_IP."
    exit 1
fi

echo "  -> Discovered NQN: $DISCOVERED_NQN"

# Step 3: Connect to the target subsystem using the dynamically discovered NQN
echo "[STEP 3/4] Connecting to the target subsystem..."
sudo scripts/rpc.py bdev_nvme_attach_controller -b NvmeTCP0 -t tcp -a "$TARGET_IP" -s 4420 -n "$DISCOVERED_NQN"

# Step 4: Verify the connection by checking for the new bdev
echo "[STEP 4/4] Verifying connection..."
sudo scripts/rpc.py bdev_get_bdevs

echo "--- SCRIPT COMPLETED SUCCESSFULLY ---"
echo "A new bdev named 'NvmeTCP0n1' should now be visible above."