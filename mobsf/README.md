# MobSF (Mobile Security Framework)

Static and dynamic analysis for Android (`.apk`, `.aab`, `.zip` source) and iOS (`.ipa`, `.zip` source) apps. Docs: <https://mobsf.github.io/Mobile-Security-Framework-MobSF/>

> **Authorized testing only.** Scan apps you own or have written permission to assess. Uploaded binaries and reports stay in the `mobsf-data` volume; delete scans when the engagement ends.

The UI/API is bound to `127.0.0.1:8000` only. Do not expose it publicly without authentication in front of it.

## 1. Start with Docker Compose

```bash
cd mobsf
cp .env.example .env
# put a generated key in .env:
sed -i.bak "s/^MOBSF_API_KEY=.*/MOBSF_API_KEY=$(openssl rand -hex 32)/" .env && rm .env.bak
docker compose up -d
docker compose logs -f mobsf   # wait until "Listening at: http://0.0.0.0:8000"
```

## 1b. Start with plain `docker run`

```bash
export MOBSF_API_KEY=$(openssl rand -hex 32)
docker run -d --name mobsf --restart unless-stopped \
  -p 127.0.0.1:8000:8000 \
  -e MOBSF_API_KEY \
  -v mobsf-data:/home/mobsf/.MobSF \
  opensecurity/mobile-security-framework-mobsf:latest
```

Stop / remove: `docker compose down` (add `-v` to also delete scans and reports).

## 2. Scan via the web UI

1. Open <http://localhost:8000>. Default login is `mobsf` / `mobsf`; the default is public, so change it. Setting new credentials via `MOBSF_USERNAME` / `MOBSF_PASSWORD` env vars needs a MobSF version that supports them. Check the docs for your image version.
2. Click **Upload & Analyze**, pick the `.apk` / `.ipa` / `.zip`.
3. Wait for static analysis, then review the report: security score, permissions, manifest/Info.plist issues, code analysis, hardcoded secrets, network security, trackers.
4. Use **PDF** / **JSON** buttons in the report to export.
5. **API Docs** (top menu) shows the REST API, and your API key.

## 3. Scan via curl (REST API)

```bash
export MOBSF_URL=http://localhost:8000
# MOBSF_API_KEY must be the same value as in .env
export MOBSF_API_KEY=$(grep '^MOBSF_API_KEY=' .env | cut -d= -f2)
```

**Upload** (returns JSON with `hash`, `file_name`, `scan_type`):

```bash
curl -s -F "file=@./app.apk" "$MOBSF_URL/api/v1/upload" \
  -H "Authorization: $MOBSF_API_KEY"
```

**Run the scan** (use values from the upload response):

```bash
curl -s -X POST "$MOBSF_URL/api/v1/scan" \
  -H "Authorization: $MOBSF_API_KEY" \
  --data-urlencode "hash=<hash>" \
  --data-urlencode "scan_type=apk" \
  --data-urlencode "file_name=app.apk"
```

**Fetch the report** (JSON and PDF):

```bash
curl -s -X POST "$MOBSF_URL/api/v1/report_json" \
  -H "Authorization: $MOBSF_API_KEY" --data-urlencode "hash=<hash>" -o report.json

curl -s -X POST "$MOBSF_URL/api/v1/download_pdf" \
  -H "Authorization: $MOBSF_API_KEY" --data-urlencode "hash=<hash>" -o report.pdf
```

**List / delete scans:**

```bash
curl -s "$MOBSF_URL/api/v1/scans" -H "Authorization: $MOBSF_API_KEY"

curl -s -X POST "$MOBSF_URL/api/v1/delete_scan" \
  -H "Authorization: $MOBSF_API_KEY" --data-urlencode "hash=<hash>"
```

`scan_type` is `apk`, `aab`, `ipa`, or `zip`. Quick summary of findings:

```bash
jq '{app: .app_name, score: .security_score, high: .code_analysis | map(select(.severity=="high")) | length}' report.json
```

(Report field names vary by MobSF version; inspect `report.json` first.)

## 4. Dynamic analysis (optional)

Needs an Android emulator or rooted device reachable over `adb` from the container. It does not work out of the box in Docker Desktop on macOS. Static analysis, the focus here, does.

## Notes

- Upgrade: `docker compose pull && docker compose up -d`. Data persists in the volume.
- To expose via Traefik, add the `proxy` network and labels like `dockscope/compose.yml`, and put auth in front.
