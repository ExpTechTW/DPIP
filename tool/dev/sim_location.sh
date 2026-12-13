#!/usr/bin/env bash
# Moves a simulator's or emulator's GPS — a place, or a route between places.
#
#     tool/dev/sim_location.sh 大安                    # stand in a preset place
#     tool/dev/sim_location.sh 25.0478,121.5170        # or at coordinates
#     tool/dev/sim_location.sh --route 大安 信義        # walk/drive between them
#     tool/dev/sim_location.sh --route 台北 台中 高雄 --speed 80   # HSR-ish
#     tool/dev/sim_location.sh --clear                 # back to no location
#     tool/dev/sim_location.sh --list                  # the presets
#
# Neither kind of test device has a GPS of its own, so without this the app
# has no 所在地: no township for Home's weather, no city for the earthquake
# cards, and nothing for the background-location track to record. A route is
# what makes the track grow, the way the device moving would.
#
# iOS hands the route to `simctl location start`, which keeps moving inside the
# simulator after this exits. The Android emulator has no route of its own, so
# this sends one `geo fix` a second and stays running — Ctrl-C stops it where
# it is. Android needs an *emulator*: a USB device's GPS cannot be set.
#
# Options:
#   --ios | --android   platform; inferred when exactly one device is up
#   -d <id>             simulator UDID / adb serial (default: the booted one)
#   --speed <m/s>       route speed (default 15 ≈ city driving)
source "$(dirname "${BASH_SOURCE[0]}")/_lib.sh"
cd "$(repo_root)"

# Preset → "lat,lng". A case, not an associative array: macOS ships bash 3.2.
place() {
  case $1 in
    大安 | 台北 | 臺北) echo 25.0263,121.5434 ;;
    信義) echo 25.0330,121.5654 ;;
    台北車站) echo 25.0478,121.5170 ;;
    板橋) echo 25.0120,121.4650 ;;
    淡水) echo 25.1700,121.4400 ;;
    基隆) echo 25.1283,121.7419 ;;
    桃園) echo 24.9936,121.3010 ;;
    新竹) echo 24.8039,120.9647 ;;
    台中 | 臺中) echo 24.1477,120.6736 ;;
    彰化) echo 24.0809,120.5385 ;;
    嘉義) echo 23.4801,120.4491 ;;
    台南 | 臺南) echo 22.9908,120.2133 ;;
    高雄) echo 22.6273,120.3014 ;;
    墾丁) echo 21.9483,120.7798 ;;
    宜蘭) echo 24.7570,121.7530 ;;
    花蓮) echo 23.9871,121.6015 ;;
    台東 | 臺東) echo 22.7583,121.1444 ;;
    澎湖) echo 23.5711,119.5793 ;;
    金門) echo 24.4321,118.3171 ;;
    馬祖) echo 26.1608,119.9497 ;;
    # Off the coast, in no township: the path where the app has to fall back
    # to the nearest coast, or refuse the fix.
    外海) echo 24.3000,122.3000 ;;
    *)
      if [[ $1 =~ ^-?[0-9]+(\.[0-9]+)?,-?[0-9]+(\.[0-9]+)?$ ]]; then
        echo "$1"
      else
        return 1
      fi
      ;;
  esac
}
presets='大安/台北 信義 台北車站 板橋 淡水 基隆 桃園 新竹 台中 彰化 嘉義 台南 高雄 墾丁 宜蘭 花蓮 台東 澎湖 金門 馬祖 外海'

platform=''
device=''
speed=15
mode=set
names=()
while (($#)); do
  case $1 in
    --ios) platform=ios ;;
    --android) platform=android ;;
    -d) device=${2:?-d needs a device id}; shift ;;
    --speed) speed=${2:?--speed needs m/s}; shift ;;
    --route) mode=route ;;
    --clear) mode=clear ;;
    --list) echo "$presets" | tr ' ' '\n'; exit 0 ;;
    -h | --help) sed -n '2,/^source/p' "$0" | sed '$d; s/^# \{0,1\}//'; exit 0 ;;
    -*) echo "unknown option: $1 (see --help)" >&2; exit 2 ;;
    *) names+=("$1") ;;
  esac
  shift
done

points=()
for name in ${names[@]+"${names[@]}"}; do
  point=$(place "$name") || { echo "unknown place '$name' — see --list, or pass lat,lng" >&2; exit 2; }
  points+=("$point")
done
case $mode in
  set) ((${#points[@]} == 1)) || { echo "give one place (or --route with two or more)" >&2; exit 2; } ;;
  route) ((${#points[@]} >= 2)) || { echo "--route needs at least two places" >&2; exit 2; } ;;
esac

if [[ -z $platform ]]; then
  ios=0 android=0
  command -v xcrun >/dev/null 2>&1 &&
    xcrun simctl list devices booted 2>/dev/null | grep -q '(Booted)' && ios=1
  command -v adb >/dev/null 2>&1 &&
    [[ -n $(adb devices | awk 'NR>1 && $2 == "device"') ]] && android=1
  if ((ios && android)); then
    echo "both an iOS simulator and an Android device are up — pass --ios or --android" >&2
    exit 2
  elif ((ios)); then
    platform=ios
  elif ((android)); then
    platform=android
  else
    echo "no booted simulator and no adb device — start one first" >&2
    exit 1
  fi
fi

if [[ $platform == ios ]]; then
  device=${device:-booted}
  case $mode in
    clear) xcrun simctl location "$device" clear ;;
    set) xcrun simctl location "$device" set "${points[0]}" ;;
    route)
      xcrun simctl location "$device" start --speed="$speed" --interval=1 "${points[@]}"
      step "moving through ${names[*]} at $speed m/s — it keeps going after this exits; --clear stops it"
      exit 0
      ;;
  esac
  step "${mode}: ${names[*]:-}"
  exit 0
fi

adb=(adb)
[[ -n $device ]] && adb+=(-s "$device")
# The emulator console takes longitude first.
fix() { "${adb[@]}" emu geo fix "${1#*,}" "${1%,*}" >/dev/null; }

case $mode in
  clear)
    # The emulator has no "no location": the closest is to stop sending, which
    # leaves it at the last fix. Say so rather than pretend.
    echo "the Android emulator cannot clear its location — it stays at the last fix" >&2
    ;;
  set)
    fix "${points[0]}"
    step "set: ${names[*]}"
    ;;
  route)
    step "moving through ${names[*]} at $speed m/s — Ctrl-C to stop"
    # One position per second along the great-circle legs, so the app's
    # location callbacks see a believable speed rather than teleports.
    python3 -I - "$speed" "${points[@]}" <<'EOF' | while read -r point; do fix "$point"; sleep 1; done
import math, sys
speed = float(sys.argv[1])
pts = [tuple(map(float, p.split(","))) for p in sys.argv[2:]]
for (a_lat, a_lng), (b_lat, b_lng) in zip(pts, pts[1:]):
    lat = math.radians((a_lat + b_lat) / 2)
    metres = math.hypot((b_lat - a_lat) * 111_195, (b_lng - a_lng) * 111_195 * math.cos(lat))
    steps = max(1, int(metres / speed))
    for i in range(steps):
        f = i / steps
        print(f"{a_lat + (b_lat - a_lat) * f:.6f},{a_lng + (b_lng - a_lng) * f:.6f}", flush=True)
print(f"{pts[-1][0]:.6f},{pts[-1][1]:.6f}", flush=True)
EOF
    # Not ${names[-1]}: negative indices arrived in bash 4.3.
    step "arrived: ${names[${#names[@]} - 1]}"
    ;;
esac
