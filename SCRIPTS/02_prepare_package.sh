#!/bin/bash
clear

# Pinned Git trees for the package directories previously fetched through SVN.
# Keep these close to the February 2021 R2S snapshot for kernel and feed compatibility.
declare -A source_urls source_commits
while read -r name url commit; do
    source_urls[$name]=$url
    source_commits[$name]=$commit
done <<'PACKAGE_SOURCES'
lede https://github.com/coolsnowwolf/lede.git cc06227463d3e3793ea0c8718891ff9035ac4e66
immortalwrt https://github.com/immortalwrt/immortalwrt.git d62577cff3cfa1be080c43a60b96f947d8b2355f
openwrt https://github.com/openwrt/openwrt.git 512229ce4967814a09ce202855e6b632d2e97a3c
node_packages https://github.com/nxhack/openwrt-node-packages.git bb9f8bfe855693cd4c19e25f23fdecb0669d043a
qiuz_luci https://github.com/QiuSimons/OpenWrt_luci-app.git 061b9efbdb959a7bf25c0779edd1158c611771ff
immortalwrt_packages https://github.com/immortalwrt/packages.git 66ba43293e01c6f2ff6b3036360bf8163e0649d0
packages_1806 https://github.com/openwrt/packages.git 736493373f3d9b1653ab26755163c1217a330826
luci_1806 https://github.com/openwrt/luci.git 20b3600d4d64bf60588cf4975c7a62104411870e
openwrt_packages https://github.com/openwrt/packages.git 66ba43293e01c6f2ff6b3036360bf8163e0649d0
passwall https://github.com/kenzok78/openwrt-passwall.git be0c47693a9577633268df198d9a3d0fee19171c
qiuz_packages https://github.com/QiuSimons/openwrt-packages.git 6820867fdd8d4e564570caa8ee2a1b9aa66809ea
helloworld https://github.com/fw876/helloworld.git 15ea3ca1a43b421b6381668e8feba7544e8e9298
lede_packages https://github.com/coolsnowwolf/packages.git abded7ec1f46fb801dcb8ea5cdac3de63832fd14
lienol_packages https://github.com/Lienol/openwrt-packages.git 66ba43293e01c6f2ff6b3036360bf8163e0649d0
dragino2 https://github.com/QiuSimons/dragino2-teasiu.git b6f78b97e7fa3a706e7554102c913603f0f1484c
tencent_ddns https://github.com/Tencent-Cloud-Plugins/tencentcloud-openwrt-plugin-ddns.git 537a537436663cb1595a49db44989fac4314d83c
sundaqiang_packages https://github.com/sundaqiang/openwrt-packages.git dc20a6e00ba57b9ff89ed2734bcc1c26e4bedff3
openclash https://github.com/vernesong/OpenClash.git a1b1162fe160792d03c1c4b7f83e5bfa394c0840
luci_theme_argon https://github.com/jerrykuku/luci-theme-argon.git e8c3cb7d98ed172568f81a1a32021325336d3dfb
luci_app_argon_config https://github.com/jerrykuku/luci-app-argon-config.git 92d63919cace3f934f06513b6f530e9201d03c78
PACKAGE_SOURCES

source_cache=$(mktemp -d) || exit 1
trap 'rm -rf -- "$source_cache"' EXIT

git_export() {
    local name=$1 source=$2 destination=$3
    local cache="$source_cache/$1" revision="${source_commits[$1]}"

    if [[ ! -d "$cache" ]]; then
        git init --bare --quiet "$cache" || exit 1
        git -C "$cache" fetch --quiet --depth=1 --no-tags "${source_urls[$name]}" "$revision" || exit 1
    fi

    local tree="$revision"
    if [[ "$source" != "." ]]; then
        tree="$revision:$source"
    fi

    printf 'Importing %s:%s at %s\n' "$name" "$source" "$revision"
    if ! (set -o pipefail
          mkdir -p -- "$destination" &&
          git -C "$cache" archive "$tree" | tar -xf - -C "$destination"); then
        printf 'Failed to import %s:%s at %s\n' "$name" "$source" "$revision" >&2
        exit 1
    fi
}

#凑合解决方案
#wget -qO - https://patch-diff.githubusercontent.com/raw/openwrt/openwrt/pull/3875.patch | patch -p1

#使用O2级别的优化
sed -i 's/Os/O2/g' include/target.mk
#更新feed
./scripts/feeds update -a
./scripts/feeds install -a -f
#irqbalance
sed -i 's/0/1/g' feeds/packages/utils/irqbalance/files/irqbalance.config
#remove annoying snapshot tag
sed -i 's,-SNAPSHOT,,g' include/version.mk
sed -i 's,-SNAPSHOT,,g' package/base-files/image-config.in

##必要的patch
wget -P target/linux/generic/pending-5.4 https://raw.githubusercontent.com/immortalwrt/immortalwrt/55488f51086c06952aeec54b3be57918fd272b13/target/linux/generic/hack-5.4/312-arm64-cpuinfo-Add-model-name-in-proc-cpuinfo-for-64bit-ta.patch || exit 1
#luci network
#patch -p1 < ../PATCH/new/main/luci_network-add-packet-steering.patch
#patch jsonc
patch -p1 < ../PATCH/new/package/use_json_object_new_int64.patch
#patch dnsmasq
patch -p1 < ../PATCH/new/package/dnsmasq-add-filter-aaaa-option.patch
patch -p1 < ../PATCH/new/package/luci-add-filter-aaaa-option.patch
cp -f ../PATCH/new/package/900-add-filter-aaaa-option.patch ./package/network/services/dnsmasq/patches/900-add-filter-aaaa-option.patch
#rm -rf ./package/base-files/files/etc/init.d/boot
#wget -P package/base-files/files/etc/init.d https://github.com/immortalwrt/immortalwrt/raw/openwrt-18.06-k5.4/package/base-files/files/etc/init.d/boot
#（从这行开始接下来4个操作全是和fullcone相关的，不需要可以一并注释掉，但极不建议
# Patch Kernel 以解决fullcone冲突
pushd target/linux/generic/hack-5.4
wget https://raw.githubusercontent.com/coolsnowwolf/lede/cc06227463d3e3793ea0c8718891ff9035ac4e66/target/linux/generic/hack-5.4/952-net-conntrack-events-support-multiple-registrant.patch || exit 1
popd
#Patch FireWall 以增添fullcone功能 
mkdir package/network/config/firewall/patches
wget -P package/network/config/firewall/patches/ https://raw.githubusercontent.com/immortalwrt/immortalwrt/0908cf1ddcc87ae4880a443c15d543211ae2fe94/package/network/config/firewall/patches/fullconenat.patch || exit 1
# Patch LuCI 以增添fullcone开关
patch -p1 < ../PATCH/new/package/luci-app-firewall_add_fullcone.patch
#FullCone 相关组件
git_export immortalwrt package/lean/openwrt-fullconenat package/network/fullconenat
#（从这行开始接下来3个操作全是和SFE相关的，不需要可以一并注释掉，但极不建议
# Patch Kernel 以支援SFE
pushd target/linux/generic/hack-5.4
wget https://raw.githubusercontent.com/coolsnowwolf/lede/cc06227463d3e3793ea0c8718891ff9035ac4e66/target/linux/generic/hack-5.4/953-net-patch-linux-kernel-to-support-shortcut-fe.patch || exit 1
popd
# Patch LuCI 以增添SFE开关
patch -p1 < ../PATCH/new/package/luci-app-firewall_add_sfe_switch.patch
# SFE 相关组件
git_export lede package/lean/shortcut-fe package/lean/shortcut-fe
git_export lede package/lean/fast-classifier package/lean/fast-classifier
cp -f ../PATCH/duplicate/shortcut-fe ./package/base-files/files/etc/init.d

##获取额外package
#（不用注释这里的任何东西，这不会对提升action的执行速度起到多大的帮助
#（不需要的包直接修改seed就好
#upx
sed -i '/patchelf pkgconf/i\tools-y += ucl upx' ./tools/Makefile
sed -i '\/autoconf\/compile :=/i\$(curdir)/upx/compile := $(curdir)/ucl/compile' ./tools/Makefile
git_export immortalwrt tools/upx tools/upx
git_export immortalwrt tools/ucl tools/ucl
#luci-app-compressed-memory
#wget -O- https://patch-diff.githubusercontent.com/raw/openwrt/openwrt/pull/2840.patch | patch -p1
(
    set -eo pipefail
    for commit in 40f1d53978deecfb21817644ed79b4801219de92 \
                  a83a0ba3ed7ebd840cba5f09c89a8c16f48d0a26 \
                  6d5fb463deb7dc074c032ba96f5795c1cdee03aa; do
        curl --fail --silent --show-error --location \
            "https://github.com/NoTengoBattery/openwrt/commit/$commit.patch" |
            patch -p1
    done
) || exit 1
mkdir ./package/new
cp -rf ../NoTengoBattery/feeds/luci/applications/luci-app-compressed-memory ./package/new/luci-app-compressed-memory
sed -i 's,include ../..,include $(TOPDIR)/feeds/luci,g' ./package/new/luci-app-compressed-memory/Makefile
cp -rf ../NoTengoBattery/package/system/compressed-memory ./package/system/compressed-memory
#R8168
git_export immortalwrt package/ctcgfw/r8168 package/new/r8168
sed -i '/r8169/d' ./target/linux/rockchip/image/armv8.mk
#更换cryptodev-linux
rm -rf ./package/kernel/cryptodev-linux
git_export openwrt package/kernel/cryptodev-linux package/kernel/cryptodev-linux
#更换Node版本
rm -rf ./feeds/packages/lang/node
git_export node_packages node feeds/packages/lang/node
rm -rf ./feeds/packages/lang/node-arduino-firmata
git_export node_packages node-arduino-firmata feeds/packages/lang/node-arduino-firmata
rm -rf ./feeds/packages/lang/node-cylon
git_export node_packages node-cylon feeds/packages/lang/node-cylon
rm -rf ./feeds/packages/lang/node-hid
git_export node_packages node-hid feeds/packages/lang/node-hid
rm -rf ./feeds/packages/lang/node-homebridge
git_export node_packages node-homebridge feeds/packages/lang/node-homebridge
rm -rf ./feeds/packages/lang/node-serialport
git_export node_packages node-serialport feeds/packages/lang/node-serialport
rm -rf ./feeds/packages/lang/node-serialport-bindings
git_export node_packages node-serialport-bindings feeds/packages/lang/node-serialport-bindings
rm -rf ./feeds/packages/lang/node-yarn
git_export node_packages node-yarn feeds/packages/lang/node-yarn
ln -sf ../../../feeds/packages/lang/node-yarn ./package/feeds/packages/node-yarn
#luci-app-freq
git_export immortalwrt package/lean/luci-app-cpufreq package/lean/luci-app-cpufreq
#京东签到
git clone --depth 1 https://github.com/jerrykuku/node-request.git package/new/node-request
git clone --depth 1 https://github.com/jerrykuku/luci-app-jd-dailybonus.git package/new/luci-app-jd-dailybonus
pushd package/new/luci-app-jd-dailybonus
sed -i 's/wget-ssl/wget/g' root/usr/share/jd-dailybonus/newapp.sh luasrc/controller/jd-dailybonus.lua
popd
#arpbind
git_export qiuz_luci lean/luci-app-arpbind package/lean/luci-app-arpbind
#patch -p1 < ../PATCH/new/package/arpbind.patch
#Adbyby
git_export lede package/lean/luci-app-adbyby-plus package/lean/luci-app-adbyby-plus
git_export lede package/lean/adbyby package/lean/adbyby
#访问控制
git_export lede package/lean/luci-app-accesscontrol package/lean/luci-app-accesscontrol
cp -rf ../PATCH/duplicate/luci-app-control-weburl ./package/new/luci-app-control-weburl
#uu加速
git_export lede package/lean/luci-app-uugamebooster package/lean/luci-app-uugamebooster
git_export lede package/lean/uugamebooster package/lean/uugamebooster
#AutoCore
git_export immortalwrt package/lean/autocore package/lean/autocore
rm -rf ./feeds/packages/utils/coremark
git_export immortalwrt_packages utils/coremark feeds/packages/utils/coremark
sed -i 's,default 2,default 8,g' feeds/packages/utils/coremark/Makefile
sed -i 's,default n,default y,g' feeds/packages/utils/coremark/Makefile

#迅雷快鸟
git clone --depth 1 https://github.com/garypang13/luci-app-xlnetacc.git package/lean/luci-app-xlnetacc
#DDNS
rm -rf ./feeds/packages/net/ddns-scripts
rm -rf ./feeds/luci/applications/luci-app-ddns
git_export lede package/lean/ddns-scripts_aliyun package/lean/ddns-scripts_aliyun
git_export lede package/lean/ddns-scripts_dnspod package/lean/ddns-scripts_dnspod
git_export packages_1806 net/ddns-scripts feeds/packages/net/ddns-scripts
git_export luci_1806 applications/luci-app-ddns feeds/luci/applications/luci-app-ddns
#Pandownload
git_export immortalwrt package/lean/pandownload-fake-server package/lean/pandownload-fake-server
#oled
git clone -b master --depth 1 https://github.com/NateLol/luci-app-oled.git package/new/luci-app-oled
#网易云解锁
git_export immortalwrt package/ctcgfw/luci-app-unblockneteasemusic package/new/UnblockNeteaseMusic
#定时重启
git_export lede package/lean/luci-app-autoreboot package/lean/luci-app-autoreboot
#argon主题
git_export luci_theme_argon . package/new/luci-theme-argon
git_export luci_app_argon_config . package/new/luci-app-argon-config
#edge主题
git clone -b master --depth 1 https://github.com/garypang13/luci-theme-edge.git package/new/luci-theme-edge
#AdGuard
git_export immortalwrt package/ctcgfw/luci-app-adguardhome package/new/luci-app-adguardhome
rm -rf ./feeds/packages/net/adguardhome
git_export openwrt_packages net/adguardhome feeds/packages/net/adguardhome
sed -i '/\t)/a\\t$(STAGING_DIR_HOST)/bin/upx --lzma --best $(GO_PKG_BUILD_BIN_DIR)/AdGuardHome' ./feeds/packages/net/adguardhome/Makefile
sed -i '/init/d' feeds/packages/net/adguardhome/Makefile
#ChinaDNS
git clone -b luci --depth 1 https://github.com/pexcn/openwrt-chinadns-ng.git package/new/luci-app-chinadns-ng
git_export passwall chinadns-ng package/new/chinadns-ng
#moschinadns
git_export qiuz_packages mos-chinadns package/new/mos-chinadns
git_export qiuz_packages luci-app-moschinadns package/new/luci-app-moschinadns
#VSSR
git_export immortalwrt package/ctcgfw/luci-app-vssr package/lean/luci-app-vssr
# Lean packages the SSR check and redir executables together.
sed -i -e 's/+shadowsocksr-libev-ssr-check +shadowsocksr-libev-ssr-redir/+shadowsocksr-libev-alt/' \
       -e 's/:shadowsocksr-libev-ssr-server/:shadowsocksr-libev-server/' \
       package/lean/luci-app-vssr/Makefile || exit 1
git_export immortalwrt package/ctcgfw/lua-maxminddb package/lean/lua-maxminddb
sed -i 's,default n,default y,g' package/lean/luci-app-vssr/Makefile
sed -i '/V2ray:v2ray/d' package/lean/luci-app-vssr/Makefile
sed -i '/plugin:v2ray/d' package/lean/luci-app-vssr/Makefile
sed -i '/result.encrypt_method/a\result.fast_open = "1"' package/lean/luci-app-vssr/root/usr/share/vssr/subscribe.lua
sed -i 's,ispip.clang.cn/all_cn.txt,cdn.jsdelivr.net/gh/QiuSimons/Chnroute/dist/chnroute/chnroute.txt,g' package/lean/luci-app-vssr/luasrc/controller/vssr.lua
sed -i 's,ispip.clang.cn/all_cn.txt,cdn.jsdelivr.net/gh/QiuSimons/Chnroute/dist/chnroute/chnroute.txt,g' package/lean/luci-app-vssr/root/usr/share/vssr/update.lua
#SSRP
git_export helloworld luci-app-ssr-plus package/lean/luci-app-ssr-plus
rm -rf ./package/lean/luci-app-ssr-plus/po/zh_Hans
pushd package/lean
#wget -qO - https://patch-diff.githubusercontent.com/raw/fw876/helloworld/pull/271.patch | patch -p1
popd
sed -i 's,default n,default y,g' package/lean/luci-app-ssr-plus/Makefile
sed -i 's,Xray:xray ,Xray:xray-core ,g' package/lean/luci-app-ssr-plus/Makefile
sed -i '/V2ray:v2ray/d' package/lean/luci-app-ssr-plus/Makefile
sed -i '/plugin:v2ray/d' package/lean/luci-app-ssr-plus/Makefile
sed -i '/result.encrypt_method/a\result.fast_open = "1"' package/lean/luci-app-ssr-plus/root/usr/share/shadowsocksr/subscribe.lua
sed -i 's,ispip.clang.cn/all_cn.txt,cdn.jsdelivr.net/gh/QiuSimons/Chnroute/dist/chnroute/chnroute.txt,g' package/lean/luci-app-ssr-plus/root/etc/init.d/shadowsocksr
sed -i 's,YW5vbnltb3Vz/domain-list-community@release/gfwlist.txt,Loyalsoldier/v2ray-rules-dat@release/gfw.txt,g' package/lean/luci-app-ssr-plus/root/etc/init.d/shadowsocksr
#SSRP依赖
rm -rf ./feeds/packages/net/xray-core
rm -rf ./feeds/packages/net/kcptun
rm -rf ./feeds/packages/net/shadowsocks-libev
rm -rf ./feeds/packages/net/proxychains-ng
git_export lede package/lean/shadowsocksr-libev package/lean/shadowsocksr-libev
git_export lede package/lean/pdnsd-alt package/lean/pdnsd
git_export lede package/lean/kcptun package/lean/kcptun
git_export lede package/lean/srelay package/lean/srelay
git_export lede package/lean/microsocks package/lean/microsocks
git_export lede package/lean/dns2socks package/lean/dns2socks
git_export lede package/lean/redsocks2 package/lean/redsocks2
git_export lede package/lean/proxychains-ng package/lean/proxychains-ng
git_export lede package/lean/ipt2socks package/lean/ipt2socks
git_export lede package/lean/simple-obfs package/lean/simple-obfs
git_export lede_packages net/shadowsocks-libev package/lean/shadowsocks-libev
git_export lede package/lean/trojan package/lean/trojan
git_export immortalwrt package/lean/tcpping package/lean/tcpping
git_export helloworld naiveproxy package/lean/naiveproxy
git_export immortalwrt package/ctcgfw/ipt2socks-alt package/lean/ipt2socks-alt

# shadowsocksr-libev的GCC 10编译错误修复
wget -qO - https://patch-diff.githubusercontent.com/raw/coolsnowwolf/lede/pull/6433.patch | patch -p1

#PASSWALL
git_export passwall luci-app-passwall package/new/luci-app-passwall
sed -i 's,default n,default y,g' package/new/luci-app-passwall/Makefile
sed -i '/V2ray:v2ray/d' package/new/luci-app-passwall/Makefile
sed -i '/plugin:v2ray/d' package/new/luci-app-passwall/Makefile
cp -f ../PATCH/new/script/move_2_services.sh ./package/new/luci-app-passwall/move_2_services.sh
pushd package/new/luci-app-passwall
bash move_2_services.sh
popd
rm -rf ./feeds/packages/net/https-dns-proxy
git_export lienol_packages net/https-dns-proxy feeds/packages/net/https-dns-proxy
git_export passwall tcping package/new/tcping
git_export passwall trojan-go package/new/trojan-go
git_export passwall brook package/new/brook
git_export passwall trojan-plus package/new/trojan-plus
git_export passwall ssocks package/new/ssocks
git_export helloworld xray-core package/new/xray-core
git_export immortalwrt package/lean/v2ray package/new/v2ray
git_export passwall v2ray-plugin package/new/v2ray-plugin
git_export passwall xray-plugin package/new/xray-plugin
#luci-app-cpulimit
cp -rf ../PATCH/duplicate/luci-app-cpulimit ./package/lean/luci-app-cpulimit
git_export immortalwrt package/ntlf9t/cpulimit package/lean/cpulimit
#订阅转换
git_export immortalwrt package/ctcgfw/subconverter package/new/subconverter
git_export immortalwrt package/ctcgfw/jpcre2 package/new/jpcre2
git_export immortalwrt package/ctcgfw/rapidjson package/new/rapidjson
git_export immortalwrt package/ctcgfw/duktape package/new/duktape
#清理内存
git_export lede package/lean/luci-app-ramfree package/lean/luci-app-ramfree
#打印机
git_export lede package/lean/luci-app-usb-printer package/lean/luci-app-usb-printer
#流量监视
git clone -b master --depth 1 https://github.com/brvphoenix/wrtbwmon.git package/new/wrtbwmon
git clone -b master --depth 1 https://github.com/brvphoenix/luci-app-wrtbwmon.git package/new/luci-app-wrtbwmon
#流量监管
git_export lede package/lean/luci-app-netdata package/lean/luci-app-netdata
#OpenClash
git_export openclash luci-app-openclash package/new/luci-app-openclash
#SeverChan
git clone -b master --depth 1 https://github.com/tty228/luci-app-serverchan.git package/new/luci-app-serverchan
#SmartDNS
rm -rf ./feeds/packages/net/smartdns
mkdir package/new/smartdns
wget -P package/new/smartdns/ https://github.com/HiGarfield/lede-17.01.4-Mod/raw/master/package/extra/smartdns/Makefile
sed -i 's,files/etc/config,$(PKG_BUILD_DIR)/package/openwrt/files/etc/config,g' ./package/new/smartdns/Makefile
#上网APP过滤
git clone -b master --depth 1 https://github.com/destan19/OpenAppFilter.git package/new/OpenAppFilter
#Docker
sed -i 's/+docker-ce/+docker \\\n\t+dockerd/g' ./feeds/luci/applications/luci-app-dockerman/Makefile
#ipv6-helper
git_export lede package/lean/ipv6-helper package/lean/ipv6-helper
#IPSEC
git_export lede package/lean/luci-app-ipsec-vpnd package/lean/luci-app-ipsec-vpnd
#Zerotier
git_export immortalwrt package/lean/luci-app-zerotier package/lean/luci-app-zerotier
cp -f ../PATCH/new/script/move_2_services.sh ./package/lean/luci-app-zerotier/move_2_services.sh
pushd package/lean/luci-app-zerotier
bash move_2_services.sh
popd
rm -rf ./feeds/packages/net/zerotier/files/etc/init.d/zerotier
#UPNP（回滚以解决某些沙雕设备的沙雕问题
rm -rf ./feeds/packages/net/miniupnpd
git_export lede_packages net/miniupnpd feeds/packages/net/miniupnpd
#KMS
git_export lede package/lean/luci-app-vlmcsd package/lean/luci-app-vlmcsd
git_export lede package/lean/vlmcsd package/lean/vlmcsd
#frp
rm -rf ./feeds/luci/applications/luci-app-frps
rm -rf ./feeds/luci/applications/luci-app-frpc
rm -rf ./feeds/packages/net/frp
rm -f ./package/feeds/packages/frp
#git clone --depth 1 https://github.com/lwz322/luci-app-frps.git package/lean/luci-app-frps
#git clone --depth 1 https://github.com/kuoruan/luci-app-frpc.git package/lean/luci-app-frpc
git_export lede package/lean/luci-app-frps package/lean/luci-app-frps
git_export lede package/lean/luci-app-frpc package/lean/luci-app-frpc
git_export lede package/lean/frp package/lean/frp
#花生壳
git_export dragino2 package/teasiu/luci-app-phtunnel package/new/luci-app-phtunnel
git_export dragino2 package/teasiu/luci-app-oray package/new/luci-app-oray
git_export dragino2 package/teasiu/phtunnel package/new/phtunnel
#腾讯DDNS
git_export tencent_ddns tencentcloud_ddns package/lean/luci-app-tencentddns
#阿里DDNS
git_export immortalwrt package/ntlf9t/luci-app-aliddns package/new/luci-app-aliddns
#WOL
git_export sundaqiang_packages luci-app-services-wolplus package/new/luci-app-services-wolplus

##最后的收尾工作
#Lets Fuck
mkdir package/base-files/files/usr/bin
cp -f ../PATCH/new/script/fuck package/base-files/files/usr/bin/fuck
cp -f ../PATCH/new/script/chinadnslist package/base-files/files/usr/bin/chinadnslist
#最大连接
sed -i 's/16384/65536/g' package/kernel/linux/files/sysctl-nf-conntrack.conf
#修改启动等待（可能无效）
sed -i 's/default "5"/default "0"/g' config/Config-images.in
#生成默认配置及缓存
rm -rf .config
exit 0
