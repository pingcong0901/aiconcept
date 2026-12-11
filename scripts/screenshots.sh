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

shot() { # name appearance language user tab [form] [route] [page] [extra args…]
  local name="$1" appearance="$2" language="$3" user="$4" tab="$5" form="${6:-}" route="${7:-}" page="${8:-}"
  shift 8 2>/dev/null || shift $#
  xcrun simctl ui "$DEVICE" appearance "$appearance"
  xcrun simctl terminate "$DEVICE" "$BUNDLE_ID" >/dev/null 2>&1 || true
  local args=(-appLanguage "$language" -demoTab "$tab")
  [ "$user" != "guest" ] && args+=(-demoUser "$user")
  [ -n "$form" ] && args+=(-demoForm "$form")
  [ -n "$route" ] && args+=(-demoRoute "$route")
  [ -n "$page" ] && args+=(-demoPage "$page")
  [ $# -gt 0 ] && args+=("$@")
  xcrun simctl launch "$DEVICE" "$BUNDLE_ID" "${args[@]}" >/dev/null
  sleep "${SHOT_WAIT:-4}"
  xcrun simctl io "$DEVICE" screenshot "$OUT/$name.png" >/dev/null
  echo "captured $name"
}

for user in customer agent admin; do
  for tab in home market bidding records me; do
    shot "${user}-${tab}" light zh-Hans "$user" "$tab"
  done
done

shot "customer-home-en" light en customer home
shot "market-buy" light zh-Hans customer market "" buy
shot "market-prize" light zh-Hans customer market "" prizePool
shot "market-keep" light zh-Hans customer market "" keep
shot "market-consign" light zh-Hans customer market "" consign
shot "customer-market-ms" light ms customer market
shot "guest-me" light zh-Hans guest me
shot "page-profile" light zh-Hans customer me "" "" profile
shot "page-wallet" light zh-Hans customer me "" "" wallet
shot "page-wallet-pressed" light zh-Hans customer me "" "" wallet -demoWalletTouch "0.88,0.18"
shot "page-transactions" light zh-Hans customer me "" "" transactions
shot "page-transaction" light zh-Hans customer me "" "" transaction
shot "page-notifications" light zh-Hans customer home "" "" notifications
shot "page-bids" light zh-Hans customer bidding "" "" bids
shot "form-agent" light zh-Hans guest home agent
shot "page-signin" light zh-Hans guest home "" "" signIn
shot "page-register" light zh-Hans guest home "" "" register
shot "admin-prize" light zh-Hans admin market "" prizePool
shot "admin-sell" light zh-Hans admin market "" sell
shot "admin-prize-editor" light zh-Hans admin market "" "" prizeEditor
shot "admin-participants" light zh-Hans admin market "" "" participants
shot "admin-orders" light zh-Hans admin market "" "" orders
SHOT_WAIT=8 shot "admin-invite" light zh-Hans admin me "" "" inviteCodes
shot "admin-keep-order" light zh-Hans admin records "" "" keepOrder
for r in auctionWon auctionLost prizeWon prizeLost; do
  shot "result-$r" light zh-Hans customer bidding "" "" result -demoResult "$r"
done
shot "admin-completed-order" light zh-Hans admin records "" "" completedOrder
shot "invoice" light zh-Hans admin records "" "" invoice
shot "legal-list" light zh-Hans customer me "" "" legal
shot "legal-doc" light zh-Hans customer me "" "" legalDoc
shot "legal-doc-en" light en customer me "" "" legalDoc
shot "legal-doc-ms" light ms customer me "" "" legalDoc
shot "legal-consent" light zh-Hans customer me "" "" consent
shot "splash" light zh-Hans guest home "" "" "" -demoSplashHold YES
