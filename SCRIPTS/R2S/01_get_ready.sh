#!/bin/bash
set -eo pipefail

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

# Backport the 21.02 host version checks for Jammy's GCC 11 and Python 3.10.
patch -d openwrt -p1 <<'HOST_PREREQUISITES'
--- a/include/prereq-build.mk
+++ b/include/prereq-build.mk
@@ -27,5 +27,5 @@
-$(eval $(call SetupHostCommand,gcc, \
-	Please install the GNU C Compiler (gcc) 4.8 or later, \
-	$(CC) -dumpversion | grep -E '^(4\.[8-9]|[5-9]\.?|10\.?)', \
-	gcc -dumpversion | grep -E '^(4\.[8-9]|[5-9]\.?|10\.?)', \
-	gcc --version | grep -E 'Apple.(LLVM|clang)' ))
+$(eval $(call SetupHostCommand,gcc, \
+	Please install the GNU C Compiler (gcc) 4.8 or later, \
+	$(CC) -dumpversion | grep -E '^(4\.[8-9]|[5-9]\.?|1[0-9]\.?)', \
+	gcc -dumpversion | grep -E '^(4\.[8-9]|[5-9]\.?|1[0-9]\.?)', \
+	gcc --version | grep -E 'Apple.(LLVM|clang)' ))
@@ -39,5 +39,5 @@
-$(eval $(call SetupHostCommand,g++, \
-	Please install the GNU C++ Compiler (g++) 4.8 or later, \
-	$(CXX) -dumpversion | grep -E '^(4\.[8-9]|[5-9]\.?|10\.?)', \
-	g++ -dumpversion | grep -E '^(4\.[8-9]|[5-9]\.?|10\.?)', \
-	g++ --version | grep -E 'Apple.(LLVM|clang)' ))
+$(eval $(call SetupHostCommand,g++, \
+	Please install the GNU C++ Compiler (g++) 4.8 or later, \
+	$(CXX) -dumpversion | grep -E '^(4\.[8-9]|[5-9]\.?|1[0-9]\.?)', \
+	g++ -dumpversion | grep -E '^(4\.[8-9]|[5-9]\.?|1[0-9]\.?)', \
+	g++ --version | grep -E 'Apple.(LLVM|clang)' ))
@@ -144,7 +144,9 @@
-$(eval $(call SetupHostCommand,python,Please install Python >= 3.5, \
-	python3.9 -V 2>&1 | grep 'Python 3', \
-	python3.8 -V 2>&1 | grep 'Python 3', \
-	python3.7 -V 2>&1 | grep 'Python 3', \
-	python3.6 -V 2>&1 | grep 'Python 3', \
-	python3.5 -V 2>&1 | grep 'Python 3', \
-	python3 -V 2>&1 | grep -E 'Python 3\.[5-9]\.?'))
+$(eval $(call SetupHostCommand,python,Please install Python >= 3.5, \
+	python3.11 -V 2>&1 | grep 'Python 3', \
+	python3.10 -V 2>&1 | grep 'Python 3', \
+	python3.9 -V 2>&1 | grep 'Python 3', \
+	python3.8 -V 2>&1 | grep 'Python 3', \
+	python3.7 -V 2>&1 | grep 'Python 3', \
+	python3.6 -V 2>&1 | grep 'Python 3', \
+	python3.5 -V 2>&1 | grep 'Python 3', \
+	python3 -V 2>&1 | grep -E 'Python 3\.([5-9]|[0-9][0-9])\.?'))
@@ -152,7 +154,9 @@
-$(eval $(call SetupHostCommand,python3,Please install Python >= 3.5, \
-	python3.9 -V 2>&1 | grep 'Python 3', \
-	python3.8 -V 2>&1 | grep 'Python 3', \
-	python3.7 -V 2>&1 | grep 'Python 3', \
-	python3.6 -V 2>&1 | grep 'Python 3', \
-	python3.5 -V 2>&1 | grep 'Python 3', \
-	python3 -V 2>&1 | grep -E 'Python 3\.[5-9]\.?'))
+$(eval $(call SetupHostCommand,python3,Please install Python >= 3.5, \
+	python3.11 -V 2>&1 | grep 'Python 3', \
+	python3.10 -V 2>&1 | grep 'Python 3', \
+	python3.9 -V 2>&1 | grep 'Python 3', \
+	python3.8 -V 2>&1 | grep 'Python 3', \
+	python3.7 -V 2>&1 | grep 'Python 3', \
+	python3.6 -V 2>&1 | grep 'Python 3', \
+	python3.5 -V 2>&1 | grep 'Python 3', \
+	python3 -V 2>&1 | grep -E 'Python 3\.([5-9]|[0-9][0-9])\.?'))
HOST_PREREQUISITES

# OpenWrt 21.02's m4 update supports the glibc used by the Jammy runner.
curl --fail --silent --show-error --location \
    https://github.com/openwrt/openwrt/commit/aa2d61eced0f63105fe663f65d4fc542c6da4aed.patch |
    patch -d openwrt -p1

cat > openwrt/feeds.conf.default <<'FEEDS'
src-git packages https://github.com/openwrt/packages.git^681eced8ba5185c91a8bc43f31baa6cb14bfec24
src-git luci https://github.com/openwrt/luci.git^d6947c9d216a0dd0f450082bc6c58ee2f59aaeec
src-git routing https://github.com/openwrt/routing.git^6f29856e60bcdda9c93c3228625257dfceb4a411
src-git telephony https://github.com/openwrt/telephony.git^a419384ef23221824c9c83bb2a2b45547be65efa
src-git freifunk https://github.com/freifunk/openwrt-packages.git^98e83ff54df7de66573f58e4c85f6605526f3cd8
FEEDS
