#!/bin/bash
set -e

checkout_source() {
    local url=$1 revision=$2 destination=$3

    git init --quiet "$destination"
    git -C "$destination" remote add origin "$url"
    git -C "$destination" fetch --quiet --no-tags --depth=1 origin "$revision"
    git -C "$destination" checkout --quiet --detach FETCH_HEAD
}

# Match the kernel patches, packages and feeds used by the February 2021 R2S config.
checkout_source https://github.com/openwrt/openwrt.git a75520c678506575ec61ab6c9925364983c5be36 openwrt
checkout_source https://github.com/NoTengoBattery/openwrt.git bc63796ffa608e8cbb5f79d429e78ad404c3260b NoTengoBattery

cat > openwrt/feeds.conf.default <<'FEEDS'
src-git packages https://github.com/openwrt/packages.git^681eced8ba5185c91a8bc43f31baa6cb14bfec24
src-git luci https://github.com/openwrt/luci.git^d6947c9d216a0dd0f450082bc6c58ee2f59aaeec
src-git routing https://github.com/openwrt/routing.git^6f29856e60bcdda9c93c3228625257dfceb4a411
src-git telephony https://github.com/openwrt/telephony.git^a419384ef23221824c9c83bb2a2b45547be65efa
src-git freifunk https://github.com/freifunk/openwrt-packages.git^98e83ff54df7de66573f58e4c85f6605526f3cd8
FEEDS
