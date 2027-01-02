#!/bin/bash
# UI smoke tests under a virtual display (needs xvfb): a random-input "monkey" on several seeds + the hot-seat flow.
# Fails on any SCRIPT ERROR or engine ERROR other than the missing audio device.
GODOT=${1:-/opt/godot/Godot_v4.4.1-stable_linux.x86_64}
cd "$(dirname "$0")/../godot"
export XDG_DATA_HOME="$(mktemp -d /tmp/tb_xdg.XXXXXX)"          # the game's settings live here for this run, never in the real user folder
XV="$(cd .. && pwd)/tools/xv.sh"                                 # xvfb-run that starts every test from fresh settings
fail=0
run() {
  local out; out=$(timeout 300 "$XV" -a -s "-screen 0 1280x720x24" "$GODOT" --path . --rendering-driver opengl3 -s "$@" 2>&1)
  local bad; bad=$(echo "$out" | grep -E "SCRIPT ERROR|^ERROR:" | grep -vE "audio|ALSA|alsa|leaked|still in use|status < 0")
  if [ -n "$bad" ]; then echo "FAIL: $*"; echo "$bad" | sort | uniq -c | head -8; fail=1; else echo "ok: $*"; fi
}
# token gates: contrast (normal + both high-contrast variants) and the raw-colour lint
for t in ui_contrast:UI.CONTRAST ui_lint_tokens:UI.LINT; do
  out=$(timeout 120 "$GODOT" --headless --path . -s tests/${t%%:*}.gd 2>&1); mark=${t##*:}; mark=${mark/./ }
  echo "$out" | grep -q "$mark PASS" && echo "ok: tests/${t%%:*}.gd" || { echo "FAIL: tests/${t%%:*}.gd"; echo "$out" | grep FAIL | head -8; fail=1; }
done
for sd in 1 2 3 4; do run tests/ui_monkey.gd -- 160 $sd; done
for sd in 5 7; do run tests/ui_hostile.gd -- 110 $sd; done                # rough play on a phone: double presses, Back at any moment, a world that changes under open windows
run tests/ui_hotseat.gd
run tests/ui_midturn.gd                                                                # leaving, loading, pressing again while the turn is worked out beside the interface
run tests/ui_online.gd -- 60 5                                                         # an online game whose line drops, whose room vanishes, whose player walks out
out=$(TB_NOANIM=1 timeout 120 "$XV" -a -s "-screen 0 1280x720x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/ui_back.gd 2>&1); echo "$out" | grep -q "UIBACK OK" && echo "ok: tests/ui_back.gd" || { echo "FAIL: tests/ui_back.gd"; echo "$out" | grep -E "FAIL|SCRIPT"; fail=1; }
mkdir -p /tmp/tb_map
for t in map_arrows map_a11y; do
  out=$(TB_NOANIM=1 timeout 500 "$XV" -a -s "-screen 0 1920x1080x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/$t.gd -- /tmp/tb_map 2>&1)
  if echo "$out" | grep -qE "^(ARROWS|MAPA11Y) OK" && ! echo "$out" | grep -qE "SCRIPT ERROR|^FAIL"; then echo "ok: tests/$t.gd"; else echo "FAIL: tests/$t.gd"; echo "$out" | grep -E "^FAIL|SCRIPT" | head -5; fail=1; fi
done
# the campaign replay: opens, scrubs, plays to its end and gives the game back untouched (wide screen, then an upright phone in Uzbek)
for v in "1440 900 napoleonic 6 en" "720 1280 medieval 6 uz"; do
  out=$(timeout 300 "$XV" -a -s "-screen 0 1440x1280x24" "$GODOT" --path . --rendering-driver opengl3 --fixed-fps 60 -s tests/replay.gd -- /tmp/tb_map $v 2>&1); echo "$out" | grep -q "REPLAY OK" && echo "ok: tests/replay.gd $v" || { echo "FAIL: tests/replay.gd $v"; echo "$out" | grep -E "^FAIL|SCRIPT" | head -5; fail=1; }
done
# performance gates: a selected province leaves the screen still (low-processor mode draws no frame); a hover / selection redrawn partially is the picture a full redraw gives
out=$(TB_NOANIM=0 timeout 280 "$XV" -a -s "-screen 0 1280x720x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/perf_idle.gd -- 1280 720 0 globe 2>&1); echo "$out" | grep -q "IDLE OK" && echo "ok: tests/perf_idle.gd" || { echo "FAIL: tests/perf_idle.gd"; echo "$out" | grep -E "IDLE|SCRIPT" | head -3; fail=1; }
out=$(TB_NOANIM=1 timeout 500 "$XV" -a -s "-screen 0 1280x720x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/map_partial.gd -- 1280 720 10 2>&1); echo "$out" | grep -q "PARTIAL OK" && echo "ok: tests/map_partial.gd" || { echo "FAIL: tests/map_partial.gd"; echo "$out" | grep -E "PARTIAL|differing pixels|SCRIPT" | head -5; fail=1; }
out=$(TB_NOANIM= timeout 500 "$XV" -a -s "-screen 0 1280x720x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/bake.gd -- 1280 720 2>&1); echo "$out" | grep -q "^BAKE OK" && echo "ok: tests/bake.gd" || { echo "FAIL: tests/bake.gd"; echo "$out" | grep -E "baked|hover|SCRIPT" | head -6; fail=1; }
out=$(TB_NOANIM= timeout 250 "$XV" -a -s "-screen 0 1280x720x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/fx_still.gd 2>&1); echo "$out" | grep -q "FX_STILL OK" && echo "ok: tests/fx_still.gd" || { echo "FAIL: tests/fx_still.gd"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
out=$(timeout 280 "$XV" -a -s "-screen 0 1280x720x24" "$GODOT" --path . --rendering-driver opengl3 --fixed-fps 30 -s tests/music.gd 2>&1); echo "$out" | grep -q "MUSIC OK" && echo "ok: tests/music.gd" || { echo "FAIL: tests/music.gd"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
# B1 / B3 / B2 / B7: dialog staging (veil, rise, click completes, fade on close, Off instant) and the war declaration (seal, the War moment, skip, Off = none); run with a fixed frame rate
for t in staging:STAGING war_moment:WAR_MOMENT event_shots:EVENT_SHOTS finale:FINALE battle_ui:BATTLE_UI conquest_fade:CONQUEST_FADE map_fx:MAP_FX era_ring:ERA_RING toast_fx:TOAST_FX sel_pulse:SEL_PULSE begin_dive:BEGIN_DIVE pick_hover:PICK_HOVER mm_flat:MM_FLAT; do
  out=$(TB_NOANIM= timeout 250 "$XV" -a -s "-screen 0 1280x720x24" "$GODOT" --path . --rendering-driver opengl3 --fixed-fps 30 -s tests/${t%%:*}.gd -- /tmp 2>&1); mark=${t##*:}
  echo "$out" | grep -q "$mark OK" && echo "ok: tests/${t%%:*}.gd" || { echo "FAIL: tests/${t%%:*}.gd"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
done
mkdir -p /tmp/tb_cc; run tests/mm_globe.gd -- /tmp/tb_cc
# the map's furniture: the bar of maps inside its frame, whole country names, an order's two armies, an army in one place at a time
for v in "1600 900 en 1.0" "844 390 ru 1.0" "1280 720 uz 1.3"; do
  set -- $v; out=$(TB_NOANIM= timeout 250 "$XV" -a -s "-screen 0 $1x$2x24" "$GODOT" --path . --rendering-driver opengl3 --fixed-fps 30 -s tests/map_marks.gd -- $v 2>&1)
  echo "$out" | grep -q "MAP_MARKS OK" && echo "ok: tests/map_marks.gd $v" || { echo "FAIL: tests/map_marks.gd $v"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
done
# the army numbers follow the province borders
out=$(TB_DPR=1.67 TB_DPI=420 TB_NOANIM=1 timeout 250 "$XV" -a -s "-screen 0 1700x800x24" "$GODOT" --path . --rendering-driver opengl3 --fixed-fps 30 -s tests/phone_desktop.gd 2>&1)
echo "$out" | grep -q "PHONE_DESKTOP OK" && echo "ok: phone_desktop" || { echo "FAIL: phone_desktop"; echo "$out" | grep -E "^FAIL|SCRIPT" | head -5; fail=1; }
out=$(TB_NOANIM=1 timeout 280 "$XV" -a -s "-screen 0 1700x1000x24" "$GODOT" --path . --rendering-driver opengl3 --fixed-fps 30 -s tests/army_rule.gd -- 1280 720 2>&1)
echo "$out" | grep -q "ARMY_RULE OK" && echo "ok: army_rule" || { echo "FAIL: army_rule"; echo "$out" | grep -E "^FAIL|SCRIPT" | head -5; fail=1; }
# alert cues: one cue per new alert, a game starts silent
out=$(TB_NOANIM= timeout 120 "$XV" -a -s "-screen 0 1920x1080x24" "$GODOT" --path . --rendering-driver opengl3 --fixed-fps 30 -s tests/alert_cues.gd 2>&1)
echo "$out" | grep -q "ALERT_CUES OK" && echo "ok: alert_cues" || { echo "FAIL: alert_cues"; echo "$out" | grep -E "^FAIL|SCRIPT" | head -5; fail=1; }
out=$(TB_NOANIM=1 timeout 280 "$XV" -a -s "-screen 0 1280x720x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/lineage_ui.gd -- /tmp 2>&1)
echo "$out" | grep -q "LINEAGE_UI OK" && echo "ok: tests/lineage_ui.gd" || { echo "FAIL: tests/lineage_ui.gd"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
out=$(TB_NOANIM=1 timeout 280 "$XV" -a -s "-screen 0 1280x720x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/institutions_ui.gd -- /tmp 2>&1)
echo "$out" | grep -q "INSTITUTIONS_UI OK" && echo "ok: tests/institutions_ui.gd" || { echo "FAIL: tests/institutions_ui.gd"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
mkdir -p /tmp/tb_acc
for lg in en ru; do
  out=$(TB_NOANIM=1 timeout 250 "$XV" -a -s "-screen 0 1280x800x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/access_ui.gd -- /tmp/tb_acc $lg 2>&1)
  echo "$out" | grep -q "ACCESS_UI OK" && echo "ok: tests/access_ui.gd $lg" || { echo "FAIL: tests/access_ui.gd $lg"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
done
out=$(TB_NOANIM=1 timeout 280 "$XV" -a -s "-screen 0 1280x720x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/estates_ui.gd -- /tmp 2>&1)
echo "$out" | grep -q "ESTATES_UI OK" && echo "ok: tests/estates_ui.gd" || { echo "FAIL: tests/estates_ui.gd"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
# UI cycle 1: hover lights a country on the map, the Council by minister with severity bars, the Raise bar text in two lines
out=$(TB_NOANIM=1 timeout 280 "$XV" -a -s "-screen 0 2000x1200x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/ui_cycle1.gd 2>&1)
echo "$out" | grep -q "UI_CYCLE1 OK" && echo "ok: tests/ui_cycle1.gd" || { echo "FAIL: tests/ui_cycle1.gd"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
out=$(TB_NOANIM=1 timeout 280 "$XV" -a -s "-screen 0 1920x1080x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/ui_numbers.gd 2>&1)
echo "$out" | grep -q "UI_NUMBERS OK" && echo "ok: tests/ui_numbers.gd" || { echo "FAIL: tests/ui_numbers.gd"; echo "$out" | grep -E "plain|SCRIPT" | head -5; fail=1; }
out=$(TB_NOANIM=1 timeout 280 "$XV" -a -s "-screen 0 1920x1080x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/tutorial_spot.gd -- /tmp 2>&1)
echo "$out" | grep -q "TUTORIAL_SPOT OK" && echo "ok: tests/tutorial_spot.gd" || { echo "FAIL: tests/tutorial_spot.gd"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
for cfg in "en 1.0" "ru 2.0"; do
  out=$(TB_NOANIM=1 timeout 280 "$XV" -a -s "-screen 0 1920x1080x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/formable_ui.gd -- /tmp $cfg 2>&1)
  echo "$out" | grep -q "FORMABLE_UI OK" && echo "ok: tests/formable_ui.gd $cfg" || { echo "FAIL: tests/formable_ui.gd $cfg"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
done
for sz in "1280 800" "1920 1080" "2560 1440"; do
  out=$(TB_NOANIM=1 timeout 280 "$XV" -a -s "-screen 0 ${sz// /x}x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/ui_drawer_seal.gd -- $sz 2>&1)
  echo "$out" | grep -q "UI_DRAWER_SEAL OK" && echo "ok: tests/ui_drawer_seal.gd $sz" || { echo "FAIL: tests/ui_drawer_seal.gd $sz"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
done
# the type floor: no text smaller than the token floor, at a 1080p screen and a small laptop
for sz in "1920 1080 11" "1280 800 9" "2560 1440 14"; do
  set -- $sz
  out=$(TB_NOANIM=1 timeout 280 "$XV" -a -s "-screen 0 2600x1500x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/ui_type_floor.gd -- $1 $2 $3 2>&1)
  echo "$out" | grep -q "UI_TYPE_FLOOR OK" && echo "ok: ui_type_floor $1x$2" || { echo "FAIL: ui_type_floor $1x$2"; echo "$out" | grep -E "below|FAIL|SCRIPT" | head -6; fail=1; }
done
out=$(TB_NOANIM=1 timeout 280 "$XV" -a -s "-screen 0 1280x720x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/loose.gd 2>&1)
echo "$out" | grep -q "LOOSE OK" && echo "ok: tests/loose.gd" || { echo "FAIL: tests/loose.gd"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
out=$(TB_NOANIM=1 timeout 250 "$XV" -a -s "-screen 0 1280x720x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/host_ui.gd 2>&1)
echo "$out" | grep -q "HOST_UI OK" && echo "ok: tests/host_ui.gd" || { echo "FAIL: tests/host_ui.gd"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
out=$(TB_NOANIM=1 timeout 250 "$XV" -a -s "-screen 0 1280x720x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/improve_ui.gd 2>&1)
echo "$out" | grep -q "IMPROVE_UI OK" && echo "ok: tests/improve_ui.gd" || { echo "FAIL: tests/improve_ui.gd"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
out=$(TB_NOANIM=1 timeout 250 "$XV" -a -s "-screen 0 1280x720x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/raise_ui.gd 2>&1)
echo "$out" | grep -q "RAISE_UI OK" && echo "ok: tests/raise_ui.gd" || { echo "FAIL: tests/raise_ui.gd"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
out=$(timeout 200 "$XV" -a -s "-screen 0 1280x720x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/emblem.gd 2>&1)
echo "$out" | grep -q "EMBLEM OK" && echo "ok: tests/emblem.gd" || { echo "FAIL: tests/emblem.gd"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
out=$(TB_NOANIM=1 timeout 250 "$XV" -a -s "-screen 0 1280x720x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/horizon_arrow.gd -- /tmp 2>&1)
echo "$out" | grep -q "HORIZON_ARROW OK" && echo "ok: tests/horizon_arrow.gd" || { echo "FAIL: tests/horizon_arrow.gd"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
out=$(TB_NOANIM=1 timeout 250 "$XV" -a -s "-screen 0 1280x720x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/war_camera.gd 2>&1)
echo "$out" | grep -q "WAR_CAMERA OK" && echo "ok: tests/war_camera.gd" || { echo "FAIL: tests/war_camera.gd"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
out=$(TB_NOANIM= timeout 250 "$XV" -a -s "-screen 0 1280x720x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/held_land.gd -- /tmp 2>&1)
echo "$out" | grep -q "HELD_LAND OK" && echo "ok: tests/held_land.gd" || { echo "FAIL: tests/held_land.gd"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
out=$(TB_NOANIM= timeout 200 "$XV" -a -s "-screen 0 1700x1000x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/title_front.gd -- 1280 720 /tmp/tf/f 2>&1)
echo "$out" | grep -q "TITLE_FRONT OK" && echo "ok: title_front" || { echo "FAIL: title_front"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
# the start: the loading screen, the hand-over to the title (wide window, then a phone held sideways)
for sz in "1280 720" "844 390"; do
  out=$(TB_NOANIM= timeout 120 "$XV" -a -s "-screen 0 1700x1000x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/boot.gd -- $sz 2>&1)
  echo "$out" | grep -q "BOOT OK" && echo "ok: boot $sz" || { echo "FAIL: boot $sz"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
done
# the names of the map lie on the ground (one place each, on their own land, none over another), and the countries of the title's globe are filled with their flags
for t in ground_names flag_land; do
  out=$(TB_NOANIM= timeout 200 "$XV" -a -s "-screen 0 1700x1000x24" "$GODOT" --path . --rendering-driver opengl3 --fixed-fps 60 -s tests/$t.gd 2>&1)
  echo "$out" | grep -qx "PASS" && ! echo "$out" | grep -q "SCRIPT ERROR" && echo "ok: $t" || { echo "FAIL: $t"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
done
out=$(TB_NOANIM= timeout 200 "$XV" -a -s "-screen 0 1700x1000x24" "$GODOT" --path . --rendering-driver opengl3 --fixed-fps 30 -s tests/title_seamless.gd -- 1280 720 2>&1)
echo "$out" | grep -q "TITLE_SEAMLESS OK" && echo "ok: title_seamless" || { echo "FAIL: title_seamless"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
# Undo through the interface (Ctrl+Z, the end of the turn closes the stack)
out=$(TB_NOANIM=1 timeout 200 "$XV" -a -s "-screen 0 1700x1000x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/undo_ui.gd -- 1280 720 2>&1)
echo "$out" | grep -q "UNDO_UI OK" && echo "ok: undo_ui" || { echo "FAIL: undo_ui"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
# the Outliner (F7): what is under way, armies and marches, pinned provinces
out=$(TB_NOANIM=1 timeout 200 "$XV" -a -s "-screen 0 1700x1000x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/outliner.gd -- 1280 720 /tmp/outl 2>&1)
echo "$out" | grep -q "OUTLINER OK" && echo "ok: outliner" || { echo "FAIL: outliner"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
# the title moves on screen at both stages (pixels differ a few seconds apart) at a desktop and a phone size
for sz in "1280 720" "2340 1080"; do
  set -- $sz
  out=$(TB_FX=light timeout 150 "$XV" -a -s "-screen 0 2400x1200x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/title_motion.gd -- $1 $2 /tmp/tm$1 2>&1)
  echo "$out" | grep -q "TITLE_MOTION OK" && echo "ok: title_motion $1x$2" || { echo "FAIL: title_motion $1x$2"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
done
# multiplayer is "coming soon" in a release: the tag, the note, no network; the Advisor's note never covers the title rows
out=$(TB_NOANIM=1 timeout 150 "$XV" -a -s "-screen 0 1920x1080x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/mp_soon.gd -- 1920 1080 2>&1)
echo "$out" | grep -q "MP_SOON OK" && echo "ok: mp_soon" || { echo "FAIL: mp_soon"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
# the Samsung S22 case (2340x1080 at 2.66 density): a district's info goes when anything else is called, every HUD button closes what it opened on a second press, windows end on the screen, a finger scrolls lists and resizes windows
for t in toggle_close:TOGGLE_CLOSE win_fit:WIN_FIT touch_scroll:TOUCH_SCROLL info_dismiss:INFO_DISMISS; do
  name=${t%%:*}; tag=${t##*:}
  out=$(TB_DPR=2.66 TB_DPI=425 TB_NOANIM=1 timeout 280 "$XV" -a -s "-screen 0 2340x1080x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/$name.gd -- 2340 1080 2>&1)
  echo "$out" | grep -q "${tag} OK" && echo "ok: $name (phone)" || { echo "FAIL: $name (phone)"; echo "$out" | grep -E "^FAIL|SCRIPT" | head -5; fail=1; }
done
out=$(TB_NOANIM=1 timeout 280 "$XV" -a -s "-screen 0 1920x1080x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/win_fit.gd -- 1920 1080 2>&1)
echo "$out" | grep -q "WIN_FIT OK" && echo "ok: win_fit (desktop)" || { echo "FAIL: win_fit (desktop)"; echo "$out" | grep -E "^FAIL|SCRIPT" | head -5; fail=1; }
# the nation name beside the gauges: a long name (English and Russian) breaks onto two lines and the gauges start where it ends, at the S22's size and on a desktop window
for spec in "2340 1080 modern congo en" "2340 1080 modern emirates ru" "1920 1080 modern congo en" "2340 1080 timurid timurid en"; do
  set -- $spec
  out=$(TB_DPR=$([ "$1" = 2340 ] && echo 2.66 || echo 1) TB_DPI=$([ "$1" = 2340 ] && echo 425 || echo 96) TB_NOANIM=1 timeout 200 "$XV" -a -s "-screen 0 $1x$2x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/hud_name_shot.gd -- $1 $2 /tmp/hud_name.png $3 $4 $5 expect 2>&1)
  echo "$out" | grep -q "HUD_NAME OK" && echo "ok: hud name $4 $5 at $1" || { echo "FAIL: hud name $4 $5 at $1"; echo "$out" | grep -E "OVERLAP|SCRIPT|name '" | head -4; fail=1; }
done
# announcement dialogs (coming soon, confirm, war, tutorial, comfort): inside the screen, medallion / title / buttons on the card's axis, nothing cut off
for spec in "2340 1080 2.66 425 en" "2340 1080 2.66 425 ru" "1920 1080 1 96 en"; do
  set -- $spec
  out=$(TB_DPR=$3 TB_DPI=$4 TB_NOANIM=1 timeout 280 "$XV" -a -s "-screen 0 $1x$2x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/dialogs_shot.gd -- $1 $2 /tmp/dlg_shots $5 expect 2>&1)
  echo "$out" | grep -q "DIALOGS OK" && echo "ok: dialogs $5 at $1" || { echo "FAIL: dialogs $5 at $1"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
done
# the Build picker opens beside the ring, inside the safe area (a phone's camera cutout at the left edge), clear of the HUD
out=$(TB_SAFE="58,0,0,0" TB_DPR=2.66 TB_DPI=425 TB_NOANIM=1 timeout 250 "$XV" -a -s "-screen 0 2340x1080x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/build_place.gd -- 2340 1080 /tmp/build_place.png expect 2>&1)
echo "$out" | grep -q "BUILD_PLACE OK" && echo "ok: build picker placement" || { echo "FAIL: build picker placement"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
# high contrast light: the dialogs, cards and windows are paper; every Bezel label in them must read on the surface under it
out=$(TB_DPR=2.66 TB_DPI=425 TB_NOANIM=1 timeout 400 "$XV" -a -s "-screen 0 2340x1080x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/light_shots.gd -- 2340 1080 /tmp light expect 2>&1)
echo "$out" | grep -q "LIGHT_CONTRAST OK" && echo "ok: light mode contrast" || { echo "FAIL: light mode contrast"; echo "$out" | grep -E "LOW CONTRAST|SCRIPT" | head -8; fail=1; }
# capital stars: none on a continent view, the big countries' at country level, every capital close in
out=$(TB_DPR=2.66 TB_DPI=425 timeout 280 "$XV" -a -s "-screen 0 2340x1080x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/capital_stars.gd -- 2340 1080 expect 2>&1)
echo "$out" | grep -q "CAPITAL_STARS OK" && echo "ok: capital stars by zoom" || { echo "FAIL: capital stars by zoom"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
# map names while the globe turns: a name follows the map, does not hop between places or sizes, and fades instead of blinking (nations at country scale, districts zoomed in)
for cfgs in "1.6 0.5" "5.6 0.12"; do
  set -- $cfgs
  out=$(TB_STEP=$2 TB_DPR=2.66 TB_DPI=425 timeout 280 "$XV" -a -s "-screen 0 2340x1080x24" "$GODOT" --path . --rendering-driver opengl3 --fixed-fps 60 -s tests/label_stability.gd -- 2340 1080 $1 expect 2>&1)
  echo "$out" | grep -q "LABEL_STABILITY OK" && echo "ok: label_stability zoom $1" || { echo "FAIL: label_stability zoom $1"; echo "$out" | grep -E "^FAIL|SCRIPT|LABELS" | head -6; fail=1; }
done
# F2 the Advisor's note (title + a long turn; Effects Off and Light; the same at a phone's density)
out=$(TB_NOANIM= timeout 290 "$XV" -a -s "-screen 0 1920x1080x24" "$GODOT" --path . --rendering-driver opengl3 --fixed-fps 30 -s tests/advisor_note.gd -- 1920 1080 2>&1)
echo "$out" | grep -q "ADVISOR_NOTE OK" && echo "ok: advisor_note 1920x1080" || { echo "FAIL: advisor_note 1920x1080"; echo "$out" | grep -E "^FAIL|SCRIPT" | head -5; fail=1; }
out=$(TB_DPR=1.67 TB_DPI=420 TB_NOANIM= timeout 290 "$XV" -a -s "-screen 0 1700x800x24" "$GODOT" --path . --rendering-driver opengl3 --fixed-fps 30 -s tests/advisor_note.gd -- 1600 720 2>&1)
echo "$out" | grep -q "ADVISOR_NOTE OK" && echo "ok: advisor_note phone density" || { echo "FAIL: advisor_note phone density"; echo "$out" | grep -E "^FAIL|SCRIPT" | head -5; fail=1; }
out=$(TB_NOANIM=1 timeout 280 "$XV" -a -s "-screen 0 1700x1000x24" "$GODOT" --path . --rendering-driver opengl3 --fixed-fps 30 -s tests/routes_flat.gd -- 1280 720 2>&1)
echo "$out" | grep -q "ROUTES_FLAT OK" && echo "ok: routes_flat" || { echo "FAIL: routes_flat"; echo "$out" | grep -E "^FAIL|SCRIPT" | head -5; fail=1; }
out=$(TB_NOANIM=1 timeout 280 "$XV" -a -s "-screen 0 1700x1000x24" "$GODOT" --path . --rendering-driver opengl3 --fixed-fps 30 -s tests/peace_grid.gd -- 1280 800 1.0 2>&1)
echo "$out" | grep -q "PEACE_GRID OK" && echo "ok: peace_grid" || { echo "FAIL: peace_grid"; echo "$out" | grep -E "^FAIL|SCRIPT" | head -5; fail=1; }
out=$(TB_NOANIM=1 timeout 280 "$XV" -a -s "-screen 0 1700x1000x24" "$GODOT" --path . --rendering-driver opengl3 --fixed-fps 30 -s tests/recruit_grid.gd -- 1280 800 1.0 2>&1)
echo "$out" | grep -q "RECRUIT_GRID OK" && echo "ok: recruit_grid" || { echo "FAIL: recruit_grid"; echo "$out" | grep -E "^FAIL|SCRIPT" | head -5; fail=1; }
out=$(TB_NOANIM=1 timeout 280 "$XV" -a -s "-screen 0 1700x1000x24" "$GODOT" --path . --rendering-driver opengl3 --fixed-fps 30 -s tests/call_grid.gd -- 1280 800 1.0 2>&1)
echo "$out" | grep -q "CALL_GRID OK" && echo "ok: call_grid" || { echo "FAIL: call_grid"; echo "$out" | grep -E "^FAIL|SCRIPT" | head -5; fail=1; }
out=$(TB_NOANIM=1 timeout 280 "$XV" -a -s "-screen 0 1700x1000x24" "$GODOT" --path . --rendering-driver opengl3 --fixed-fps 30 -s tests/menu_grid.gd -- 1280 800 1.0 2>&1)
echo "$out" | grep -q "MENU_GRID OK" && echo "ok: menu_grid" || { echo "FAIL: menu_grid"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
out=$(TB_NOANIM=1 timeout 280 "$XV" -a -s "-screen 0 1700x1000x24" "$GODOT" --path . --rendering-driver opengl3 --fixed-fps 30 -s tests/menu_pieces.gd 2>&1)
echo "$out" | grep -q "MENU_PIECES OK" && echo "ok: menu_pieces" || { echo "FAIL: menu_pieces"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
out=$(TB_NOANIM=1 timeout 280 "$XV" -a -s "-screen 0 1700x1000x24" "$GODOT" --path . --rendering-driver opengl3 --fixed-fps 30 -s tests/budget_grid.gd -- 1280 800 1.0 en 2>&1)
echo "$out" | grep -q "BUDGET_GRID OK" && echo "ok: budget_grid" || { echo "FAIL: budget_grid"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
out=$(TB_NOANIM=1 timeout 280 "$XV" -a -s "-screen 0 1700x1000x24" "$GODOT" --path . --rendering-driver opengl3 --fixed-fps 30 -s tests/decrees_grid.gd -- 1280 800 1.0 en 2>&1)
echo "$out" | grep -q "DECREES_GRID OK" && echo "ok: decrees_grid" || { echo "FAIL: decrees_grid"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
out=$(TB_NOANIM=1 timeout 280 "$XV" -a -s "-screen 0 1700x1000x24" "$GODOT" --path . --rendering-driver opengl3 --fixed-fps 30 -s tests/nations_grid.gd -- 1280 800 1.0 en 2>&1)
echo "$out" | grep -q "NATIONS_GRID OK" && echo "ok: nations_grid" || { echo "FAIL: nations_grid"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
out=$(TB_NOANIM=1 timeout 280 "$XV" -a -s "-screen 0 1700x1000x24" "$GODOT" --path . --rendering-driver opengl3 --fixed-fps 30 -s tests/call_tick.gd -- 1280 800 1.0 2>&1)
echo "$out" | grep -q "CALL_TICK OK" && echo "ok: call_tick" || { echo "FAIL: call_tick"; echo "$out" | grep -E "^FAIL|SCRIPT" | head -5; fail=1; }
out=$(TB_NOANIM=1 timeout 280 "$XV" -a -s "-screen 0 1700x1000x24" "$GODOT" --path . --rendering-driver opengl3 --fixed-fps 30 -s tests/nations_live.gd 2>&1)
echo "$out" | grep -q "NATIONS_LIVE OK" && echo "ok: nations_live" || { echo "FAIL: nations_live"; echo "$out" | grep -E "^FAIL|SCRIPT" | head -5; fail=1; }
out=$(TB_NOANIM=1 timeout 280 "$XV" -a -s "-screen 0 1700x1000x24" "$GODOT" --path . --rendering-driver opengl3 --fixed-fps 30 -s tests/attack_marks.gd -- 1280 800 2>&1)
echo "$out" | grep -q "ATTACK_MARKS OK" && echo "ok: attack_marks" || { echo "FAIL: attack_marks"; echo "$out" | grep -E "^FAIL|SCRIPT" | head -5; fail=1; }
out=$(TB_NOANIM=1 timeout 280 "$XV" -a -s "-screen 0 1700x1000x24" "$GODOT" --path . --rendering-driver opengl3 --fixed-fps 30 -s tests/rel_card.gd -- 1280 800 1.0 2>&1)
echo "$out" | grep -q "REL_CARD OK" && echo "ok: rel_card" || { echo "FAIL: rel_card"; echo "$out" | grep -E "^FAIL|SCRIPT" | head -5; fail=1; }
out=$(TB_NOANIM=1 timeout 280 "$XV" -a -s "-screen 0 1700x1000x24" "$GODOT" --path . --rendering-driver opengl3 --fixed-fps 30 -s tests/build_stable.gd -- 1280 800 2>&1)
echo "$out" | grep -q "BUILD_STABLE OK" && echo "ok: build_stable" || { echo "FAIL: build_stable"; echo "$out" | grep -E "^FAIL|SCRIPT" | head -5; fail=1; }
# the country plate at country level, the Develop choice
for t in country_plate:COUNTRY_PLATE needs_lists:NEEDS_LISTS develop_modal:DEVELOP_MODAL build_move:BUILD_MOVE ruler_resize:RULER_RESIZE; do
  out=$(TB_NOANIM=1 timeout 250 "$XV" -a -s "-screen 0 1700x1000x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/${t%%:*}.gd -- 1280 800 2>&1); mark=${t##*:}
  echo "$out" | grep -q "$mark OK" && echo "ok: tests/${t%%:*}.gd" || { echo "FAIL: tests/${t%%:*}.gd"; echo "$out" | grep -E "FAIL|SCRIPT" | head -5; fail=1; }
done
# no widows: no wrapped text ends on a line of one or two words (every language)
for cfg in "en 1280 800" "ru 1280 800" "uz 1280 800"; do
  set -- $cfg
  out=$(TB_LANG=$1 TB_NOANIM=1 timeout 400 "$XV" -a -s "-screen 0 1700x1000x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/widow_scan.gd -- $2 $3 2>&1)
  echo "$out" | grep -q "WIDOW_SCAN OK" && echo "ok: widow_scan $cfg" || { echo "FAIL: widow_scan $cfg"; echo "$out" | grep -E "^WIDOW:|SCRIPT" | head -6; fail=1; }
done
out=$(TB_NOANIM=1 timeout 280 "$XV" -a -s "-screen 0 1700x1000x24" "$GODOT" --path . --rendering-driver opengl3 --fixed-fps 30 -s tests/ring_clear.gd -- 1280 800 2>&1)
echo "$out" | grep -q "RING_CLEAR OK" && echo "ok: ring_clear" || { echo "FAIL: ring_clear"; echo "$out" | grep -E "^FAIL|SCRIPT" | head -5; fail=1; }
for k in move attack; do
  out=$(TB_KIND=$k TB_NOANIM=1 timeout 280 "$XV" -a -s "-screen 0 1700x1000x24" "$GODOT" --path . --rendering-driver opengl3 --fixed-fps 30 -s tests/move_grid.gd -- 1280 800 1.0 2>&1)
  echo "$out" | grep -q "MOVE_GRID OK" && echo "ok: move_grid $k" || { echo "FAIL: move_grid $k"; echo "$out" | grep -E "^FAIL|SCRIPT" | head -5; fail=1; }
done
for cfg in "1280 800 1.0 en" "844 390 1.0 ru"; do                                  # the three ways to attack, the commander's window, the last offer
  set -- $cfg
  out=$(TB_NOANIM=1 timeout 200 "$XV" -a -s "-screen 0 ${1}x${2}x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/ui_battle.gd -- $1 $2 $3 $4 2>&1)
  echo "$out" | grep -q "UI BATTLE PASS" && echo "ok: ui_battle $cfg" || { echo "FAIL: ui_battle $cfg"; echo "$out" | grep -E "^FAIL|SCRIPT" | head -5; fail=1; }
done
run tests/ui_cmdcard.gd -- /tmp/tb_cc 1280 720
run tests/ui_cmdcard.gd -- /tmp/tb_cc 540 960
# HUD / command-card layout: no overlap with End Turn, nothing off screen, 48 u hit areas (stage sizes in design units: desktop 2098x1180, phone 844x390 / 800x360, portrait 540x960; x text scales)
for cfg in "2098 1180 1.0" "2098 1180 1.5" "844 390 1.0" "844 390 2.0" "800 360 1.0" "1280 720 1.5" "540 960 1.0" "540 960 2.0"; do
  out=$(TB_NOANIM=1 timeout 120 "$XV" -a -s "-screen 0 1280x720x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/ui_hud_layout.gd -- /tmp/tb_cc $cfg 2>&1)
  echo "$out" | grep -q "UI_HUD_LAYOUT OK" && echo "ok: ui_hud_layout $cfg" || { echo "FAIL: ui_hud_layout $cfg"; echo "$out" | grep -E "^FAIL|SCRIPT" | head -5; fail=1; }
done
# the goals: the plate on the map, the window, the award cards and medal notes, the Hall, from a deed into a game
out=$(timeout 200 "$XV" -a -s "-screen 0 1280x720x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/ui_goals.gd 2>&1); echo "$out" | grep -q "UI GOALS OK" && echo "ok: tests/ui_goals.gd" || { echo "FAIL: tests/ui_goals.gd"; echo "$out" | grep -E "^FAIL|SCRIPT" | head -5; fail=1; }
out=$(timeout 200 "$XV" -a -s "-screen 0 1280x720x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/ui_pace.gd 2>&1); echo "$out" | grep -q "UI PACE OK" && echo "ok: tests/ui_pace.gd" || { echo "FAIL: tests/ui_pace.gd"; echo "$out" | grep -E "^FAIL|SCRIPT" | head -5; fail=1; }
# the History tree: opened from the dock, begun, given up, a fork closed; desktop, a phone held sideways, and upright
for cfg in "1280 720 en" "1920 1080 ru" "800 360 uz" "540 960 ru"; do
  out=$(TB_NOANIM=1 timeout 200 "$XV" -a -s "-screen 0 1920x1080x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/ui_history_tree.gd -- $cfg 2>&1)
  echo "$out" | grep -q "HISTORY UI PASS" && echo "ok: ui_history_tree $cfg" || { echo "FAIL: ui_history_tree $cfg"; echo "$out" | grep -E "^FAIL|SCRIPT" | head -5; fail=1; }
done
# negotiation dial flow (animation on) and the overflow audit (labels / buttons wider than their room) over sizes, text scales and languages
out=$(timeout 200 "$XV" -a -s "-screen 0 1280x720x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/ui_nego.gd 2>&1); echo "$out" | grep -q "UI_NEGO OK" && echo "ok: tests/ui_nego.gd" || { echo "FAIL: tests/ui_nego.gd"; echo "$out" | grep -E "^FAIL|SCRIPT" | head -5; fail=1; }
out=$(TB_NOANIM=1 timeout 200 "$XV" -a -s "-screen 0 1280x720x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/ui_windows.gd 2>&1); echo "$out" | grep -q "UI_WINDOWS OK" && echo "ok: tests/ui_windows.gd" || { echo "FAIL: tests/ui_windows.gd"; echo "$out" | grep -E "^FAIL|SCRIPT" | head -5; fail=1; }
out=$(timeout 200 "$XV" -a -s "-screen 0 1280x720x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/ui_resize.gd 2>&1); echo "$out" | grep -q "UI_RESIZE OK" && echo "ok: tests/ui_resize.gd" || { echo "FAIL: tests/ui_resize.gd"; echo "$out" | grep -E "^FAIL|SCRIPT" | head -5; fail=1; }
for cfg in "1280 720 1.0 en" "800 360 1.0 uz" "1920 1080 1.5 en" "1920 1080 1.5 ru"; do
  out=$(TB_NOANIM=1 timeout 200 "$XV" -a -s "-screen 0 1920x1080x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/ui_overflow.gd -- $cfg 2>&1)
  echo "$out" | grep -q "OVERFLOW_AUDIT 0 findings" && echo "ok: ui_overflow $cfg" || { echo "FAIL: ui_overflow $cfg"; echo "$out" | grep -E "OVERFLOW |SCRIPT" | head -5; fail=1; }
done
# the phone stage (an S22: 2340 x 1080 at 2.66) at the two large text sizes
for cfg in "2340 1080 1.5 en" "2340 1080 2.0 en" "2340 1080 2.0 ru" "2340 1080 2.0 uz"; do
  out=$(TB_DPR=2.66 TB_DPI=425 TB_NOANIM=1 timeout 250 "$XV" -a -s "-screen 0 2340x1080x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/ui_overflow.gd -- $cfg 2>&1)
  echo "$out" | grep -q "OVERFLOW_AUDIT 0 findings" && echo "ok: ui_overflow phone stage $cfg" || { echo "FAIL: ui_overflow phone stage $cfg"; echo "$out" | grep -E "OVERFLOW |SCRIPT" | head -5; fail=1; }
done
# portrait is not shipped (Android and the project are landscape-locked): reported, never fatal
out=$(TB_NOANIM=1 timeout 200 "$XV" -a -s "-screen 0 1920x1080x24" "$GODOT" --path . --rendering-driver opengl3 -s tests/ui_overflow.gd -- 540 960 2.0 ru 2>&1)
echo "$out" | grep -q "OVERFLOW_AUDIT 0 findings" && echo "ok: ui_overflow 540 960 2.0 ru (portrait, informational)" || echo "info: portrait 540x960 at 200% ru has overflow items (not shipped, not counted)"
[ $fail -eq 0 ] && echo "UI PASS" || echo "UI FAIL"
exit $fail
