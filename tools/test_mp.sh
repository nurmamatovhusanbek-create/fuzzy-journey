#!/bin/bash
# Local 2-client multiplayer integration test (server + host + guest as separate Godot processes)
cd "$(dirname "$0")/../godot"
GD=${1:-${GODOT:-/opt/godot/Godot_v4.4.1-stable_linux.x86_64}}
PORT=${PORT:-8090}
rm -f /tmp/mp_code.txt /tmp/mp_*.log
$GD --headless --path . res://src/net/server.tscn -- --port $PORT > /tmp/mp_server.log 2>&1 &
SP=$!
sleep 6
$GD --headless --path . -s tests/mp_client.gd -- host $PORT 60 > /tmp/mp_host.log 2>&1 &
HP=$!
sleep 1
timeout 120 $GD --headless --path . -s tests/mp_client.gd -- join $PORT 76 > /tmp/mp_join.log 2>&1
wait $HP 2>/dev/null
kill $SP 2>/dev/null
echo "== host"; grep -E "^\[|SCRIPT|ERROR" /tmp/mp_host.log | grep -v ALSA
echo "== join"; grep -E "^\[|SCRIPT|ERROR" /tmp/mp_join.log | grep -v ALSA
# pass criteria: both clients reached turn 5 with identical mirrored checksums, the world moved on between turns, and the pact one asked and the other granted stands on both sides
D=$(grep -o "checksum=[0-9]*" /tmp/mp_host.log | sort -u | wc -l); P=$(cat /tmp/mp_host.log /tmp/mp_join.log | grep -c "pact=true")
[ "$D" -ge 3 ] && [ "$P" -eq 2 ] || { echo "MP FAIL: the mirrored world stands still ($D states) or the pact is missing ($P of 2)"; exit 1; }
H=$(grep "turn=5" /tmp/mp_host.log | sed 's/.*checksum=\([0-9]*\).*/\1/'); J=$(grep "turn=5" /tmp/mp_join.log | sed 's/.*checksum=\([0-9]*\).*/\1/')
HF=$(grep "turn=5" /tmp/mp_host.log | sed 's/.*fp=\(-*[0-9]*\).*/\1/'); JF=$(grep "turn=5" /tmp/mp_join.log | sed 's/.*fp=\(-*[0-9]*\).*/\1/')
if [ -n "$H" ] && [ "$H" == "$J" ] && [ -n "$HF" ] && [ "$HF" == "$JF" ]; then echo "MP OK (checksum $H, systems fingerprint $HF)"; grep "turn=5" /tmp/mp_host.log | tail -1; exit 0; else echo "MP FAIL host=$H/$HF join=$J/$JF"; exit 1; fi
