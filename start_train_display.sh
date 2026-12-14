#!/bin/sh
# Starts the train board on boot (called by upstart/train-display.conf).

ENV_FILE=/mnt/us/.env

# Load settings and export them to the Lua scripts.
# tr strips Windows line endings in case .env was edited on a PC.
if [ ! -f "$ENV_FILE" ]; then
    echo "Missing $ENV_FILE (copy .env.example and fill it in)"
    exit 1
fi
set -a
eval "$(tr -d '\r' < "$ENV_FILE")"
set +a

# Wi-Fi on, wait until internet works (max ~2 min)
lipc-set-prop com.lab126.cmd wirelessEnable 1
i=0
until ping -c 1 -W 2 8.8.8.8 >/dev/null 2>&1 || [ $i -ge 60 ]; do
    sleep 2; i=$((i+1))
done

# No sleep, no light, no Kindle UI
lipc-set-prop com.lab126.powerd preventScreenSaver 1
lipc-set-prop com.lab126.powerd flIntensity 0
echo 0 > /sys/class/backlight/max77696-bl/brightness
stop lab126_gui 2>/dev/null || stop framework

while true
do
    /usr/bin/lua /mnt/us/display.lua &
    DPID=$!
    /usr/bin/lua /mnt/us/touch.lua &
    TPID=$!
    wait $DPID
    kill $TPID 2>/dev/null
    sleep 2
done
