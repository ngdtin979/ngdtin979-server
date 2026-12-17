# ngdtin979-server

Zero-dependency pure `x86_64` Assembly (`static ELF64`, no `libc`, direct Linux syscalls) Ubuntu root web dashboard on port `5556` with ephemeral RAM-only Google Authenticator (RFC 6238 TOTP) authentication.

Author: `ngdtin979-`
License: `GNU GPLv3`

## Architecture & Security Model
- **Zero Dependencies:** Assembled with GNU `as` and linked with `ld -static -nostdlib`. No `libc`, no dynamic libraries, no external web assets.
- **Ephemeral RAM-Only TOTP Key:** On startup as `root` (`sudo ngdtin979-server`), a 160-bit secret is generated using `RDSEED` / `RDRAND` (fallback `getrandom`), locked in RAM (`mlock`), printed once as a 32-character Base32 `TOTP Key` and `otpauth://` URI, and never written to disk.
- **Silent Background Daemon:** Double-forks / `setsid`, writes `/run/ngdtin979-server.pid`, redirects `stdin/stdout/stderr` to `/dev/null`, and serves HTTP on `0.0.0.0:5556` via `epoll`.
- **Key Rotation:** Running `sudo ngdtin979-server stop` wipes all secrets from RAM and exits. Starting again generates a brand-new TOTP key, invalidating any leaked key or session.
- **Brute-Force & Replay Protection:** Constant-time comparison, per-step anti-replay, per-IP lockout (`5` failures -> `900s` HTTP `429`), global rate limit, `HttpOnly; SameSite=Strict` session cookies bound to client IPv4.

## Download Prebuilt Binary (GitHub Actions Cloud Build)
Every push and release tag is built, verified (`static ELF64`, zero dynamic dependencies, full root integration test), and published automatically via GitHub Actions:
```bash
curl -fsSLO https://github.com/ngdtin979/ngdtin979-server/releases/latest/download/ngdtin979-server-linux-x86_64
curl -fsSLO https://github.com/ngdtin979/ngdtin979-server/releases/latest/download/ngdtin979-server-linux-x86_64.sha256
sha256sum -c ngdtin979-server-linux-x86_64.sha256
chmod +x ngdtin979-server-linux-x86_64
sudo ./ngdtin979-server-linux-x86_64
```

## Build & Run (Ubuntu x86_64)
```bash
bash build.sh
sudo python3 tests/verify.py ./ngdtin979-server
sudo ./ngdtin979-server
# Add the printed TOTP Key to Google Authenticator, then open http://<server-ip>:5556
sudo ./ngdtin979-server stop
```

## Production HTTPS Recommendation
For public internet access, place Nginx TLS 1.3 in front of `127.0.0.1:5556` so TOTP codes and session cookies are encrypted in transit.
