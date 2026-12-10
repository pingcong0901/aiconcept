#!/usr/bin/env bash
# Boots an iPhone simulator and captures every tab for each role.
# Usage: scripts/screenshots.sh <path/to/AIConcept.app> <output-dir>
set -euo pipefail

APP="$1"
OUT="$2"
BUNDLE_ID="com.aiconcept.app"
mkdir -p "$OUT"

DEVICE=$(xcrun simctl list devices available -j \
  | python3 -c 'import json,sys
d=json.load(sys.stdin)["devices"]
c=[x for r,l in d.items() if "iOS" in r for x in l if x["name"].startswith("iPhone") and "Pro" in x["name"] and "Max" not in x["name"]]
print(sorted(c,key=lambda x:x["name"])[-1]["udid"])')
echo "Using simulator $DEVICE"
xcrun simctl boot "$DEVICE" || true
xcrun simctl bootstatus "$DEVICE" -b
xcrun simctl status_bar "$DEVICE" override --time "9:41" --batteryState charged --batteryLevel 100 --cellularBars 4 || true
xcrun simctl install "$DEVICE" "$APP"

shot() { # name appearance language user tab [form] [route]
  local name="$1" appearance="$2" language="$3" user="$4" tab="$5" form="${6:-}" route="${7:-}"
  xcrun simctl ui "$DEVICE" appearance "$appearance"
  xcrun simctl terminate "$DEVICE" "$BUNDLE_ID" >/dev/null 2>&1 || true
  local args=(-appLanguage "$language" -demoTab "$tab")
  [ "$user" != "guest" ] && args+=(-demoUser "$user")
  [ -n "$form" ] && args+=(-demoForm "$form")
  [ -n "$route" ] && args+=(-demoRoute "$route")
  xcrun simctl launch "$DEVICE" "$BUNDLE_ID" "${args[@]}" >/dev/null
  sleep 4
  xcrun simctl io "$DEVICE" screenshot "$OUT/$name.png" >/dev/null
  echo "captured $name"
}

for user in customer agent admin; do
  for tab in home market bidding records me; do
    shot "${user}-${tab}" light zh-Hans "$user" "$tab"
  done
done

shot "customer-home-dark" dark zh-Hans customer home
shot "agent-home-dark" dark zh-Hans agent home
shot "admin-home-dark" dark zh-Hans admin home
shot "customer-bidding-dark" dark zh-Hans customer bidding
shot "customer-home-en" light en customer home
shot "market-buy" light zh-Hans customer market "" buy
shot "market-prize" light zh-Hans customer market "" prizePool
shot "market-keep" light zh-Hans customer market "" keep
shot "market-consign-dark" dark zh-Hans customer market "" consign
shot "admin-records-zh" light zh-Hans admin records
shot "customer-market-ms" light ms customer market
shot "guest-me" light zh-Hans guest me
shot "form-sell" light zh-Hans customer home sell
shot "form-agent-dark" dark zh-Hans guest home agent
