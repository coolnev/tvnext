#!/bin/bash
set -euo pipefail
export LC_ALL=C
umask 022
cd "$(dirname "$0")"
app=/opt/tvnext-captions
conf=/etc/tvnext-captions
name=tvnext-captions
die(){ echo "ERROR: $*" >&2; exit 1; }
[[ $(id -u) == 0 ]] || die 'Run with sudo bash install.sh'
. /etc/os-release
[[ $ID == ubuntu && ( $VERSION_ID == 22.04 || $VERSION_ID == 24.04 ) && $(uname -m) == x86_64 ]] || die 'Ubuntu 22.04/24.04 x86_64 required'
grep -qw avx2 /proc/cpuinfo || die 'AVX2 required for this test'
[[ $(nproc) -ge 4 ]] || die 'At least 4 vCPU required'
awk '/MemTotal/ {if ($2 < 5700000) exit 1} /MemAvailable/ {if ($2 < 3600000) exit 1}' /proc/meminfo || die 'Need 6 GB RAM with 3.5 GB available'
[[ $(df -Pk /opt | awk 'END{print $4}') -gt 8000000 ]] || die 'Need 8 GB free in /opt'
command -v ss >/dev/null || die 'Install iproute2'
if [[ -n $(ss -lntH 'sport = :18443') ]] && ! systemctl is-active --quiet "$name"; then die 'TCP 18443 already occupied';fi
echo 'System check passed.'
if [[ ${1:-} == --check ]];then exit 0;fi
[[ -z ${1:-} ]] || die 'Unsupported option'
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends python3-venv python3-pip ca-certificates curl openssl libgomp1
if ! id "$name" >/dev/null 2>&1;then useradd --system --user-group --home-dir /nonexistent --shell /usr/sbin/nologin "$name";fi
install -d -m 755 "$app" "$app/models" "$app/models/base.en" "$app/models/m2m"
install -d -m 750 -g "$name" "$conf"
python3 -m venv "$app/venv"
py="$app/venv/bin/python"
"$py" -m pip install --no-cache-dir --upgrade pip
"$py" -m pip install --only-binary=:all: --no-cache-dir -r requirements.txt
"$py" -c 'import ctranslate2, sentencepiece, faster_whisper, uvicorn, fastapi'
while read -r hash file;do
  target="$app/models/$file"
  if [[ -f $target ]] && echo "$hash  $target" | sha256sum -c --status;then continue;fi
  if [[ $file == m2m/* ]];then
    url="https://huggingface.co/JustFrederik/m2m_100_418m_ct2_int8/resolve/1aeed44db4dd61a486bba44acf54c76507082a2c/${file#m2m/}"
  else
    url="https://huggingface.co/Systran/faster-whisper-base.en/resolve/main/${file#base.en/}"
  fi
  echo "Downloading $file ..."
  curl -fL --retry 4 --connect-timeout 20 --max-time 2400 --proto '=https' --proto-redir '=https' -o "$target.part" "$url"
  echo "$hash  $target.part" | sha256sum -c -
  chmod 644 "$target.part"
  mv "$target.part" "$target"
done < models.sha256
install -m 644 server.py "$app/"
install -m 644 tvnext-captions.service /etc/systemd/system/
install -m 755 manage.sh /usr/local/sbin/tvnext-captions
umask 077
if [[ ! -s $conf/server.key || ! -s $conf/server.crt ]] || ! openssl x509 -checkend 86400 -noout -in "$conf/server.crt" >/dev/null;then
  openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -sha256 -nodes -days 730 -subj '/CN=TVNext Captions' -addext 'subjectAltName=IP:127.0.0.1' -keyout "$conf/server.key" -out "$conf/server.crt"
fi
if [[ ! -s $conf/token ]];then
 python3 -c 'import secrets; print("".join(secrets.choice("0123456789") for _ in range(16)))' >"$conf/token"
fi
if [[ ! -f $conf/settings ]];then
 threads=$(( $(nproc)-2 )); (( threads<=6 )) || threads=6
 echo "THREADS=$threads" >"$conf/settings"
fi
chown root:"$name" "$conf"/{server.crt,server.key,token,settings}
chmod 640 "$conf"/{server.crt,server.key,token,settings}
systemctl daemon-reload
systemctl enable "$name"
systemctl restart "$name"
for n in {1..120};do
 if printf 'Authorization: Bearer %s\n' "$(cat "$conf/token")" | curl -fs --max-time 3 --noproxy '*' --cacert "$conf/server.crt" -H @- https://127.0.0.1:18443/ready | grep -q '"ready"';then
   echo 'OK: Models loaded. Compare the fingerprint with the TV before typing the code.'
   exec /usr/local/sbin/tvnext-captions show
 fi
 sleep 1
done
journalctl -u "$name" -n 16 --no-pager
die 'Local readiness check failed'
