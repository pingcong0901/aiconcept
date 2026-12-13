#!/usr/bin/env python3
"""在 App ID（com.aiconcept.app）上开启 Push Notifications 能力（App Store Connect API）。
用法：enable_push_capability.py <AuthKey.p8> <KEY_ID> <ISSUER_ID> [bundle id]
只用 Python 标准库 + openssl 命令签 ES256。失败只警告，不中断发布。"""
import base64, json, subprocess, sys, time, urllib.request, urllib.error

key_path, key_id, issuer = sys.argv[1:4]
bundle = sys.argv[4] if len(sys.argv) > 4 else "com.aiconcept.app"

def b64(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()

def der_to_raw(der: bytes) -> bytes:
    # ECDSA DER: 30 len 02 lr r 02 ls s → r||s, each 32 bytes
    i = 2 if der[1] < 0x80 else 3
    assert der[i] == 2; lr = der[i + 1]; r = der[i + 2:i + 2 + lr]; i = i + 2 + lr
    assert der[i] == 2; ls = der[i + 1]; s = der[i + 2:i + 2 + ls]
    return r[-32:].rjust(32, b"\0") + s[-32:].rjust(32, b"\0")

now = int(time.time())
head = b64(json.dumps({"alg": "ES256", "kid": key_id, "typ": "JWT"}).encode())
body = b64(json.dumps({"iss": issuer, "iat": now, "exp": now + 900, "aud": "appstoreconnect-v1"}).encode())
der = subprocess.run(["openssl", "dgst", "-sha256", "-sign", key_path], input=f"{head}.{body}".encode(),
                     capture_output=True, check=True).stdout
token = f"{head}.{body}.{b64(der_to_raw(der))}"

def api(method, path, payload=None):
    req = urllib.request.Request("https://api.appstoreconnect.apple.com" + path, method=method,
                                 data=json.dumps(payload).encode() if payload else None,
                                 headers={"Authorization": f"Bearer {token}", "Content-Type": "application/json"})
    with urllib.request.urlopen(req) as res:
        return json.loads(res.read() or b"{}")

try:
    ids = [d for d in api("GET", f"/v1/bundleIds?filter[identifier]={bundle}&limit=50")["data"]
           if d["attributes"]["identifier"] == bundle]
    if not ids:
        print(f"::warning title=推送能力::找不到 App ID {bundle}"); sys.exit(0)
    bid = ids[0]["id"]
    caps = [c["attributes"]["capabilityType"] for c in api("GET", f"/v1/bundleIds/{bid}/bundleIdCapabilities")["data"]]
    if "PUSH_NOTIFICATIONS" in caps:
        print("::notice title=推送能力::App ID 已开启 Push Notifications")
    else:
        api("POST", "/v1/bundleIdCapabilities", {"data": {
            "type": "bundleIdCapabilities", "attributes": {"capabilityType": "PUSH_NOTIFICATIONS"},
            "relationships": {"bundleId": {"data": {"type": "bundleIds", "id": bid}}}}})
        print("::notice title=推送能力::已为 App ID 开启 Push Notifications")
except urllib.error.HTTPError as e:
    print(f"::warning title=推送能力::App Store Connect API {e.code}: {e.read().decode()[:300]}")
except Exception as e:  # noqa
    print(f"::warning title=推送能力::{e}")
