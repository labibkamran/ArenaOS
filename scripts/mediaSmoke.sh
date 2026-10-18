#!/usr/bin/env bash
# Media pipeline smoke test (FR-3.2): unknown key rejected, real RTMP publish -> HLS 200, revoke severs ingest < 2 s, revoked key rejected
set -euo pipefail
API="${API:-http://localhost:8080}"
RTMP="${RTMP:-rtmp://localhost:1935}"
HLS="${HLS:-http://localhost:8888}"
LOG="$(mktemp -d)"

publish() {
  timeout "$2" ffmpeg -hide_banner -loglevel error -re -f lavfi -i testsrc=size=640x360:rate=25 -f lavfi -i sine=frequency=440 \
    -c:v libx264 -pix_fmt yuv420p -profile:v baseline -preset veryfast -tune zerolatency -g 25 -c:a aac -f flv "$RTMP/live/$1" >"$LOG/$1.log" 2>&1 || true
}

active_streams() { curl -s "$API/metrics" | awk '/^nascon_active_streams_total/ {print $2}'; }

key=$(curl -s -X POST "$API/audit/v1/stream/key" -H 'Content-Type: application/json' \
  -d '{"action":"generate","player_id":"player-alpha-2","label":"media-smoke"}' | python3 -c 'import json,sys; print(json.load(sys.stdin)["stream_key"])')
echo "generated $key"

publish sk_live_unknown000000 6
[ "$(active_streams)" = "0" ] && echo "PASS unknown key rejected" || { echo "FAIL unknown key published"; exit 1; }

publish "$key" 60 &
for _ in $(seq 1 40); do [ "$(active_streams)" = "1" ] && break; sleep 0.25; done
code=$(curl -s -o /dev/null -w '%{http_code}' "$HLS/live/$key/index.m3u8")
[ "$code" = "200" ] && echo "PASS HLS playlist 200 while publishing" || { echo "FAIL HLS $code"; exit 1; }

start=$(date +%s%N)
curl -s -X POST "$API/audit/v1/stream/key" -H 'Content-Type: application/json' -d '{"action":"revoke","player_id":"player-alpha-2"}' >/dev/null
for _ in $(seq 1 40); do [ "$(active_streams)" = "0" ] && break; sleep 0.05; done
elapsed=$(( ($(date +%s%N) - start) / 1000000 ))
[ "$(active_streams)" = "0" ] && [ "$elapsed" -lt 2000 ] && echo "PASS revoke severed ingest in ${elapsed} ms" || { echo "FAIL ingest still live after ${elapsed} ms"; exit 1; }
wait

publish "$key" 6
[ "$(active_streams)" = "0" ] && echo "PASS revoked key rejected" || { echo "FAIL revoked key published"; exit 1; }
status=$(curl -s -o /dev/null -w '%{http_code}' -X POST "$API/media/auth" -H 'Content-Type: application/json' -d "{\"action\":\"publish\",\"path\":\"live/$key\"}")
[ "$status" = "409" ] && echo "PASS media auth hook answers 409 KEY_REVOKED" || { echo "FAIL hook returned $status"; exit 1; }
