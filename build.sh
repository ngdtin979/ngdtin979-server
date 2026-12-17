#!/bin/bash
set -eu
mkdir -p build
as --64 -I src -o build/crypto_totp.o src/crypto_totp.s
as --64 -I src -o build/http.o src/http.s
as --64 -I src -o build/sys_api.o src/sys_api.s
as --64 -I src -o build/ui_assets.o src/ui_assets.s
as --64 -I src -o build/main.o src/main.s
ld -static -nostdlib --gc-sections -z noexecstack -o ngdtin979-server \
  build/main.o build/crypto_totp.o build/http.o build/sys_api.o build/ui_assets.o
strip --strip-all ngdtin979-server
ls -lh ngdtin979-server
