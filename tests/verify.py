import base64
import hashlib
import hmac
import json
import os
import re
import struct
import subprocess
import sys
import time
import urllib.error
import urllib.request
def totp_now(key_b32):
    secret = base64.b32decode(key_b32)
    step = int(time.time()) // 30
    digest = hmac.new(secret, struct.pack(">Q", step), hashlib.sha1).digest()
    offset = digest[19] & 0x0F
    code_int = (struct.unpack(">I", digest[offset:offset + 4])[0] & 0x7FFFFFFF) % 1000000
    return f"{code_int:06d}"
def http_req(path, method="GET", body=None, cookie=None, csrf=None):
    headers = {}
    data = None
    if body is not None:
        data = body.encode("utf-8")
        headers["Content-Type"] = "application/json"
    if cookie:
        headers["Cookie"] = cookie
    if csrf:
        headers["X-CSRF-Token"] = csrf
    req = urllib.request.Request("http://127.0.0.1:5556" + path, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=10) as resp:
            return resp.status, dict(resp.headers), resp.read().decode("utf-8", "replace")
    except urllib.error.HTTPError as err:
        return err.code, dict(err.headers), err.read().decode("utf-8", "replace")
def main():
    binary = sys.argv[1] if len(sys.argv) > 1 else "./ngdtin979-server"
    tmp_rw = "/tmp/ngdtin979_ci_rw.txt"
    try:
        out1 = subprocess.check_output([binary], text=True, timeout=10)
        m1 = re.search(r"^TOTP Key:\s*([A-Z2-7]{32})$", out1, re.M)
        assert m1, f"Missing 32-char TOTP Key in output: {out1}"
        key1 = m1.group(1)
        assert f"secret={key1}" in out1, "Missing secret in TOTP URI"
        assert os.path.exists("/run/ngdtin979-server.pid"), "Missing PID file"
        st, _, body = http_req("/")
        assert st == 200 and "Verify TOTP" in body, f"GET / failed: {st}"
        st, _, _ = http_req("/api/overview")
        assert st == 401, f"Unauth /api/overview expected 401, got {st}"
        code = totp_now(key1)
        st, hdrs, body = http_req("/api/login", "POST", json.dumps({"code": code}))
        assert st == 200, f"Login failed: {st} {body}"
        cookie = hdrs.get("Set-Cookie", "").split(";")[0]
        assert cookie.startswith("ngdtin_sid="), f"Invalid cookie: {cookie}"
        csrf = json.loads(body).get("csrf", "")
        assert len(csrf) == 64, f"Invalid csrf length: {len(csrf)}"
        st, _, _ = http_req("/api/login", "POST", json.dumps({"code": code}))
        assert st == 401, f"Anti-replay expected 401, got {st}"
        st, _, body = http_req("/api/session", cookie=cookie)
        assert st == 200 and json.loads(body).get("csrf") == csrf, "Session CSRF mismatch"
        st, _, body = http_req("/api/overview", cookie=cookie)
        ov = json.loads(body)
        assert st == 200 and "hostname" in ov and "rdtscp_cycles" in ov, f"Overview failed: {st}"
        st, _, body = http_req("/api/procs", cookie=cookie)
        assert st == 200 and "procs" in json.loads(body), f"Procs failed: {st}"
        st, _, body = http_req("/api/services", cookie=cookie)
        assert st == 200 and "output" in json.loads(body), f"Services failed: {st}"
        st, _, body = http_req("/api/network", cookie=cookie)
        nw = json.loads(body)
        assert st == 200 and "sockets" in nw and "ufw" in nw, f"Network failed: {st}"
        st, _, _ = http_req("/api/fs/list", "POST", json.dumps({"path": "/etc"}), cookie=cookie)
        assert st == 403, f"Missing CSRF expected 403, got {st}"
        st, _, body = http_req("/api/fs/list", "POST", json.dumps({"path": "/etc"}), cookie=cookie, csrf=csrf)
        assert st == 200 and "hosts" in json.loads(body).get("entries", []), f"FS list failed: {st}"
        st, _, _ = http_req("/api/fs/write", "POST", json.dumps({"path": tmp_rw, "content": "CI_ASM_OK\n"}), cookie=cookie, csrf=csrf)
        assert st == 200, f"FS write failed: {st}"
        st, _, body = http_req("/api/fs/read", "POST", json.dumps({"path": tmp_rw}), cookie=cookie, csrf=csrf)
        assert st == 200 and json.loads(body).get("output") == "CI_ASM_OK\n", f"FS read mismatch: {body}"
        st, _, body = http_req("/api/exec", "POST", json.dumps({"cmd": "id"}), cookie=cookie, csrf=csrf)
        assert st == 200 and "uid=0(root)" in json.loads(body).get("output", ""), f"Exec id failed: {body}"
        st, _, _ = http_req("/api/logout", "POST", "{}", cookie=cookie, csrf=csrf)
        assert st == 200, f"Logout failed: {st}"
        st, _, _ = http_req("/api/overview", cookie=cookie)
        assert st == 401, f"Post-logout expected 401, got {st}"
        locks = [http_req("/api/login", "POST", json.dumps({"code": "000000"}))[0] for _ in range(6)]
        assert 429 in locks, f"Lockout expected 429 in {locks}"
        subprocess.check_call([binary, "stop"], timeout=10)
        time.sleep(0.5)
        assert not os.path.exists("/run/ngdtin979-server.pid"), "PID file not removed on stop"
        out2 = subprocess.check_output([binary], text=True, timeout=10)
        m2 = re.search(r"^TOTP Key:\s*([A-Z2-7]{32})$", out2, re.M)
        assert m2 and m2.group(1) != key1, "TOTP Key did not rotate on restart"
        print("ALL_CI_CHECKS_PASSED")
    finally:
        subprocess.run([binary, "stop"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        if os.path.exists(tmp_rw):
            os.remove(tmp_rw)
if __name__ == "__main__":
    main()
