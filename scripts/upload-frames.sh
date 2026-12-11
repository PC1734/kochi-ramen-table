#!/usr/bin/env bash
# Uploads frames/desktop and frames/mobile to the Supabase bucket `ramen` under frames/,
# overwriting what's there, with Cache-Control: max-age=31536000 (one year).
# Needs SUPABASE_SERVICE_ROLE_KEY in .env (git-ignored). Run after ./scripts/extract-frames.sh.
# Usage: ./scripts/upload-frames.sh
set -euo pipefail
cd "$(dirname "$0")/.."

PROJECT_URL="https://phdyomwyhllzwpigmpio.supabase.co"
BUCKET="ramen"
CACHE_SECONDS=31536000

[ -f .env ] || { echo "No .env file. Create it with: SUPABASE_SERVICE_ROLE_KEY=your-key"; exit 1; }
KEY=$(grep -E '^SUPABASE_SERVICE_ROLE_KEY=' .env | head -1 | cut -d= -f2- | tr -d '"'"'"' \r')
[ -n "$KEY" ] || { echo "SUPABASE_SERVICE_ROLE_KEY is empty in .env — paste the key after the = sign."; exit 1; }
[ -d frames/desktop ] && [ -d frames/mobile ] || { echo "No frames/ yet — run ./scripts/extract-frames.sh first."; exit 1; }

# Auth headers go in a private temp file so the key never appears in `ps` or in output.
WORK=$(mktemp -d); trap 'rm -rf "$WORK"' EXIT; chmod 700 "$WORK"
printf 'Authorization: Bearer %s\napikey: %s\n' "$KEY" "$KEY" > "$WORK/auth"
unset KEY

# Fail fast on a wrong key or bucket name, before uploading 800 files.
code=$(curl -s -o "$WORK/check" -w '%{http_code}' -H @"$WORK/auth" "$PROJECT_URL/storage/v1/bucket/$BUCKET")
[ "$code" = 200 ] || { echo "Couldn't reach bucket '$BUCKET' (HTTP $code): $(cat "$WORK/check")"; echo "Check the key is the service_role one."; exit 1; }

upload() { # $1 = local path, e.g. frames/desktop/0001.webp — uploaded to the same path in the bucket
  curl -s -o /dev/null -w '%{http_code}' --retry 3 --retry-all-errors -X POST \
    -H @"$WORK/auth" -H "x-upsert: true" -H "cache-control: max-age=$CACHE_SECONDS" -H "Content-Type: image/webp" \
    --data-binary @"$1" "$PROJECT_URL/storage/v1/object/$BUCKET/$1"
}
export -f upload; export WORK PROJECT_URL BUCKET CACHE_SECONDS

FILES=$(find frames/desktop frames/mobile -name '*.webp' | sort)
TOTAL=$(echo "$FILES" | wc -l | tr -d ' ')
echo "Uploading $TOTAL frames to $BUCKET/frames/ …"
echo "$FILES" | xargs -P 8 -I{} bash -c 'c=$(upload "{}"); [ "$c" = 200 ] || echo "{} $c"' > "$WORK/failed" || true

if [ -s "$WORK/failed" ]; then
  echo "$(wc -l < "$WORK/failed" | tr -d ' ') uploads failed:"; head -20 "$WORK/failed"; exit 1
fi

# Verify every public URL and the cache header.
echo "Checking public URLs …"
echo "$FILES" | xargs -P 16 -I{} sh -c 'c=$(curl -s -o /dev/null -w "%{http_code}" "'"$PROJECT_URL"'/storage/v1/object/public/'"$BUCKET"'/{}"); [ "$c" = 200 ] || echo "{} $c"' > "$WORK/missing" || true
if [ -s "$WORK/missing" ]; then echo "$(wc -l < "$WORK/missing" | tr -d ' ') frames not publicly reachable:"; head -20 "$WORK/missing"; exit 1; fi
echo "desktop: $(ls frames/desktop | wc -l | tr -d ' ')  mobile: $(ls frames/mobile | wc -l | tr -d ' ')  — all public."
curl -sI "$PROJECT_URL/storage/v1/object/public/$BUCKET/frames/mobile/0001.webp" | grep -i '^cache-control' || true
