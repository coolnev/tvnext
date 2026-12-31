#!/bin/bash
set -euo pipefail
cd /etc/tvnext-captions
case "${1:-show}" in
 rotate)
    umask 077
    python3 -c 'import secrets; print("".join(secrets.choice("0123456789") for _ in range(16)))' >token.tmp
    chown root:tvnext-captions token.tmp
    chmod 640 token.tmp
    mv token.tmp token
    systemctl restart tvnext-captions
    ;;
 stats) printf 'Authorization: Bearer %s\n' "$(cat token)" | curl --noproxy "*" -fsS --cacert server.crt -H @- https://127.0.0.1:18443/stats | python3 -m json.tool; exit ;;
 status) exec systemctl status tvnext-captions --no-pager ;;
 stop) exec systemctl disable --now tvnext-captions ;;
 start) exec systemctl enable --now tvnext-captions ;;
 show) ;;
 *) echo 'Usage: tvnext-captions show|stats|status|rotate|stop|start';exit 2;;
esac
echo 'HTTPS TCP 18443'
printf 'TV fingerprint: '
openssl x509 -in server.crt -outform DER | sha256sum | cut -c1-24 | tr a-f A-F | sed -E 's/(....)/\1 /g'
printf 'Private TV code: '
cat token
