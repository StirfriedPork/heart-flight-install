#!/usr/bin/env bash
set -euo pipefail
umask 077
self=$(readlink -f "$0")
fail(){ echo "$*" >&2; exit 1; }
[[ $EUID == 0 && $(uname -m) == x86_64 && $(uname -s) == Linux ]] || fail '需要 Linux x86_64 和 root'
action=${1:-install}
dir=/opt/apps/heart-flight
state=$dir/.updates
file=$dir/compose.deploy.yaml
base=https://github.com/StirfriedPork/heart-flight-install/releases
case "$action" in install|check|retry|rollback) ;; *) fail 'install/check/retry/rollback';; esac
for x in flock curl openssl sha256sum docker systemctl; do command -v "$x" >/dev/null || fail "缺少 $x"; done
docker info >/dev/null
docker compose version
mkdir -p "$state"
cd "$dir"
exec 9>"$state/lock"
flock -n 9 || fail '已有更新正在运行'
tmp=$(mktemp -d "$state/tmp.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
dc(){ docker compose -p heart-flight -f "$1" "${@:2}"; }
start(){
 dc "$1" up -d --pull never --wait --wait-timeout 100 || return 1
 curl -fsS --max-time 8 http://127.0.0.1:8080/health | grep -F '"ok":true' || return 1
 curl -fsS --max-time 8 http://127.0.0.1:8080/ | grep -F 'id="flight"' >/dev/null || return 1
}
replace(){ cp "$1" "$2.new" && mv -f "$2.new" "$2"; }
rollback(){
 [[ -s $state/previous ]] || fail '没有可回滚的旧版本'
 replace "$state/previous" "$file"
 start "$file" || fail '旧版本恢复失败，请检查 docker logs heart-flight'
 rm -f "$state/pending"
 echo '已恢复旧版镜像，数据卷保持不变'
}
if [[ -f $file ]]; then
 grep -qx '# heart-flight deploy v2' "$file" || fail '发现非本安装器配置，停止'
elif docker container inspect heart-flight >/dev/null 2>&1 || [[ -e compose.yaml ]]; then
 fail '发现其他部署方式，请先检查容器及数据卷'
fi
if [[ -e $state/pending ]]; then
 cp "$state/pending" "$state/failed"
 rollback
fi
if [[ $action == rollback ]]; then
 sed -n 's/^# serial //p' "$file" > "$state/failed"
 rollback
 exit 0
fi
get(){ curl --proto '=https' --proto-redir '=https' -fsSL --connect-timeout 15 --max-time 300 --retry 2 "$1" -o "$2"; }
cat > "$tmp/pub" <<'KEY'
-----BEGIN PUBLIC KEY-----
MIIBojANBgkqhkiG9w0BAQEFAAOCAY8AMIIBigKCAYEAxT6GMQ9SAs8cjoy7HK/x
2enK1VccRjZ1cc1Aq1YaEznr97Afgmkx9aRzfh/j5rIG01O4XwJHfV8uq1kprho4
1SsEGmHO7YaIRtgLku3Hh5XNAc+6WqaI3QVGmsjpOOHmBMh+BcXIatzd4I60XaRN
JGRP6HKFYqL7k6td1o518ETveQBQ9MH5J78TVn/CAXPoPb0s+sjnl5iL5yiqEwUC
dHb+lhJtsrp+EEcKoHYGRTdZat9wmj8FVcELNawkyfowu/Gygr0+GSPvtvLpHZz/
fJr00ChoCjFhHvOtHExRJsK07/+nW8JQIG9/NnLGEF6LRYa3Db5uhNWpWGFkkyzK
L9/zRcZUH5ou/Eptvm2DKY3tY1RY6ecz5gYGM5WM2/Ue0HwvvJHGjKeNYOVWoPlo
7GfCiWqovPqFK/lRDYing94yKU7+swYtwu3KVFQhthQkzy+HkwU6kWc7aELPpjlk
PUFHZkEwH5Xhn/F4TwDhAeZ56STPnWlwUGFz1MjCFN5XAgMBAAE=
-----END PUBLIC KEY-----
KEY
enable_timer(){
 [[ $action == install ]] || return 0
 install -m 700 "$self" "$state/runner"
 cat > /etc/systemd/system/heart-flight-update.service <<UNIT
[Unit]
Description=Verify and update Heart Flight
After=network-online.target docker.service
Requires=docker.service
[Service]
Type=oneshot
ExecStart=/bin/bash $state/runner check
TimeoutStartSec=1800
UNIT
 cat > /etc/systemd/system/heart-flight-update.timer <<'UNIT'
[Unit]
Description=Check Heart Flight releases every ten minutes
[Timer]
OnBootSec=2min
OnUnitActiveSec=10min
[Install]
WantedBy=timers.target
UNIT
 systemctl daemon-reload
 systemctl enable heart-flight-update.timer
 systemctl restart heart-flight-update.timer
 systemctl is-active heart-flight-update.timer
}
get "$base/latest/download/manifest.txt" "$tmp/meta"
read -r serial sha sum < "$tmp/meta"
[[ $serial =~ ^[1-9][0-9]{0,14}$ && $sha =~ ^[a-f0-9]{40}$ && $sum =~ ^[a-f0-9]{64}$ ]] || fail '清单错误'
url=$base/download/build-$serial
get "$url/manifest.sig" "$tmp/sig"
openssl dgst -sha256 -verify "$tmp/pub" -signature "$tmp/sig" "$tmp/meta"
current=0
if [[ -f $file ]]; then current=$(sed -n 's/^# serial //p' "$file"); current=${current:-0}; fi
if (( serial <= current )); then
 echo "当前版本 $current，无需升级"
 if [[ $action == install ]]; then start "$file"; enable_timer; fi
 exit 0
fi
if [[ $action != retry && -f $state/failed ]] && grep -qx "$serial" "$state/failed"; then
 echo "版本 $serial 已隔离；手动 retry 可重试"
 [[ $action == check ]] && exit 0
 exit 1
fi
get "$url/heart-flight.tar.gz" "$tmp/image.gz"
echo "$sum  $tmp/image.gz" | sha256sum -c -
docker load -i "$tmp/image.gz"
image=heart-flight:sha-$sha
docker image inspect "$image" >/dev/null
candidate=$tmp/candidate
if [[ -s $file ]]; then
 grep -Eq '^    image: heart-flight:[a-z0-9-]+$' "$file" || fail '无法识别原有镜像配置'
 sed -e '/^# serial /d' -e "s|^    image: .*|    image: $image|" "$file" > "$candidate"
else
 cat > "$candidate" <<YAML
# heart-flight deploy v2
services:
  game:
    image: $image
    container_name: heart-flight
    ports:
      - "8080:8080"
    volumes:
      - flight-data:/app/standalone/data
    restart: unless-stopped
    healthcheck:
      test: ["CMD","node","-e","fetch('http://127.0.0.1:8080/health').then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))"]
      interval: 10s
      timeout: 5s
      retries: 5
volumes:
  flight-data:
YAML
fi
echo "# serial $serial" >> "$candidate"
dc "$candidate" config --quiet
if [[ -s $file ]]; then
 replace "$file" "$state/previous"
 echo "$serial" > "$state/pending"
fi
replace "$candidate" "$file"
if ! start "$file"; then
 dc "$file" logs --tail 30 game || true
 if [[ -e $state/pending ]]; then
  echo "$serial" > "$state/failed"
  rollback
 else
  rm -f "$file"
  dc "$candidate" down || true
 fi
 fail "版本 $serial 启动失败"
fi
rm -f "$state/pending" "$state/failed"
enable_timer
echo "已部署 build-$serial，端口 8080"
