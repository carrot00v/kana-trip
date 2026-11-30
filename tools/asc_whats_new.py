#!/usr/bin/env python3
"""TestFlight 빌드의 "테스트할 내용"(What to Test)을 App Store Connect API로 넣는다.

  python3 tools/asc_whats_new.py [--wait] [--build 2]

- 글은 docs/release-notes.md 맨 위 절(첫 "## " 제목 아래부터 다음 "## " 앞까지)을 쓴다.
- 빌드를 고르지 않으면 이 앱의 가장 최근 빌드를 쓴다. --wait면 처리가 끝날 때까지 기다린다.
- 키는 저장소 밖에 둔다: ~/.appstoreconnect/private_keys/AuthKey_<KEY_ID>.p8
  키 ID와 Issuer ID는 환경 변수 ASC_KEY_ID, ASC_ISSUER_ID 또는 ~/.appstoreconnect/config.json.
- 외부 패키지 없이 openssl로 ES256 서명한다. 키 내용은 출력하지 않는다.
"""

import argparse
import base64
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BUNDLE_ID = "com.carrotlab.kanatrip"
API = "https://api.appstoreconnect.apple.com/v1"
LOCALE = "ko"


def config() -> tuple[str, str, Path]:
    cfg = {}
    p = Path.home() / ".appstoreconnect" / "config.json"
    if p.exists():
        cfg = json.loads(p.read_text())
    kid = os.environ.get("ASC_KEY_ID") or cfg.get("keyID")
    iss = os.environ.get("ASC_ISSUER_ID") or cfg.get("issuerID")
    if not kid or not iss:
        sys.exit("ASC_KEY_ID / ASC_ISSUER_ID 가 없습니다")
    key = Path.home() / ".appstoreconnect" / "private_keys" / f"AuthKey_{kid}.p8"
    return kid, iss, key


def b64(b: bytes) -> str:
    return base64.urlsafe_b64encode(b).rstrip(b"=").decode()


def der_to_raw(der: bytes) -> bytes:
    # ECDSA DER(SEQUENCE{INTEGER r, INTEGER s}) → r||s 각 32바이트
    i = 2 if der[1] < 0x80 else 2 + (der[1] & 0x7F)
    out = b""
    for _ in range(2):
        assert der[i] == 0x02
        n = der[i + 1]
        v = der[i + 2:i + 2 + n].lstrip(b"\x00")
        out += v.rjust(32, b"\x00")
        i += 2 + n
    return out


def token() -> str:
    kid, iss, key = config()
    now = int(time.time())
    head = b64(json.dumps({"alg": "ES256", "kid": kid, "typ": "JWT"}).encode())
    body = b64(json.dumps({"iss": iss, "iat": now, "exp": now + 1000, "aud": "appstoreconnect-v1"}).encode())
    msg = f"{head}.{body}".encode()
    der = subprocess.run(["openssl", "dgst", "-sha256", "-sign", str(key)], input=msg,
                         capture_output=True, check=True).stdout
    return f"{head}.{body}.{b64(der_to_raw(der))}"


def call(method: str, path: str, data: dict | None = None):
    url = path if path.startswith("http") else API + path
    req = urllib.request.Request(url, method=method, data=json.dumps(data).encode() if data else None)
    req.add_header("Authorization", f"Bearer {token()}")
    req.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            raw = r.read()
            return json.loads(raw) if raw else None
    except urllib.error.HTTPError as e:
        sys.exit(f"App Store Connect 응답 {e.code}: {e.read().decode()[:400]}")


def notes() -> str:
    text = (ROOT / "docs" / "release-notes.md").read_text()
    parts = text.split("\n## ")
    if len(parts) < 2:
        sys.exit("release-notes.md 에 빌드 절이 없습니다")
    section = parts[1].split("\n", 1)[1].strip()
    return section[:4000]


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--build", help="빌드 번호. 없으면 가장 최근 빌드")
    ap.add_argument("--wait", action="store_true", help="처리가 끝날 때까지 기다린다(최대 60분)")
    a = ap.parse_args()

    app = call("GET", f"/apps?filter[bundleId]={BUNDLE_ID}")["data"][0]["id"]
    deadline = time.time() + 3600
    while True:
        q = f"/builds?filter[app]={app}&sort=-uploadedDate&limit=1"
        if a.build:
            q += f"&filter[version]={a.build}"
        builds = call("GET", q)["data"]
        if builds:
            b = builds[0]
            state = b["attributes"]["processingState"]
            if state == "VALID" or not a.wait:
                break
            if state in ("FAILED", "INVALID"):
                sys.exit(f"빌드 처리 실패: {state}")
        if time.time() > deadline:
            sys.exit("처리를 기다리다 시간이 다 됐습니다")
        print("처리 중… 1분 뒤 다시 봄", flush=True)
        time.sleep(60)

    bid, ver = b["id"], b["attributes"]["version"]
    text = notes()
    locs = call("GET", f"/builds/{bid}/betaBuildLocalizations")["data"]
    loc = next((l for l in locs if l["attributes"]["locale"] == LOCALE), None)
    if loc:
        call("PATCH", f"/betaBuildLocalizations/{loc['id']}",
             {"data": {"type": "betaBuildLocalizations", "id": loc["id"], "attributes": {"whatsNew": text}}})
    else:
        call("POST", "/betaBuildLocalizations",
             {"data": {"type": "betaBuildLocalizations", "attributes": {"locale": LOCALE, "whatsNew": text},
                       "relationships": {"build": {"data": {"type": "builds", "id": bid}}}}})
    print(f"빌드 {ver}({b['attributes']['processingState']})에 테스트할 내용을 넣었습니다 ({len(text)}자)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
