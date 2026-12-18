#!/usr/bin/env bash
# Upload a local media file to Creasion and print its media id.
#
# Usage: upload_media.sh <file_path> [content_type]
#
# Steps:
#   1. POST /v1/media              -> { media, upload: { url } }
#   2. PUT  <upload.url>           (presigned S3 URL, expires after 300 s)
#   3. POST /v1/media/{id}/confirm -> { status: "ready" }
#
# On success prints one line: MEDIA_ID=media_...
# Requires CREASION_API_KEY in the environment. The key is never printed.

set -euo pipefail

API_BASE="${CREASION_API_BASE:-https://creasionapp.com/v1}"
WARN_MB=80

die() {
  echo "error: $*" >&2
  exit 1
}

[ $# -ge 1 ] || die "usage: $(basename "$0") <file_path> [content_type]"
FILE="$1"
CONTENT_TYPE="${2:-}"

[ -n "${CREASION_API_KEY:-}" ] || die "CREASION_API_KEY is not set. Export it in your shell profile (see README)."
[ -f "$FILE" ] || die "file not found: $FILE"
command -v curl >/dev/null 2>&1 || die "curl is required"

# Content type from the extension unless given.
if [ -z "$CONTENT_TYPE" ]; then
  EXT="$(printf '%s' "${FILE##*.}" | tr '[:upper:]' '[:lower:]')"
  case "$EXT" in
    mp4) CONTENT_TYPE="video/mp4" ;;
    mov) CONTENT_TYPE="video/quicktime" ;;
    jpg | jpeg) CONTENT_TYPE="image/jpeg" ;;
    png) CONTENT_TYPE="image/png" ;;
    webp) CONTENT_TYPE="image/webp" ;;
    *) die "cannot detect content type for .$EXT; pass it as the second argument" ;;
  esac
fi

# File size: macOS (BSD stat) first, then Linux (GNU stat).
SIZE_BYTES="$(stat -f%z "$FILE" 2>/dev/null || stat -c%s "$FILE" 2>/dev/null)" ||
  die "cannot read file size: $FILE"
SIZE_MB="$(awk -v b="$SIZE_BYTES" 'BEGIN { printf "%.1f", b / 1048576 }')"
FILENAME="$(basename "$FILE")"
echo "file: $FILENAME ($SIZE_MB MB, $CONTENT_TYPE)" >&2

if awk -v b="$SIZE_BYTES" -v w="$WARN_MB" 'BEGIN { exit !(b > w * 1048576) }'; then
  echo "warning: file is over $WARN_MB MB. The upload URL expires after 300 s;" >&2
  echo "         on a slow connection, compress a web-ready MP4 copy first." >&2
fi

# Read one field (dotted path such as upload.url) from JSON on stdin.
json_get() {
  local path="$1"
  if command -v python3 >/dev/null 2>&1; then
    python3 -c '
import json, sys
value = json.load(sys.stdin)
for key in sys.argv[1].split("."):
    value = value.get(key) if isinstance(value, dict) else None
print("" if value is None else value)
' "$path"
  elif command -v jq >/dev/null 2>&1; then
    jq -r ".${path} // empty"
  else
    die "python3 or jq is required to read API responses"
  fi
}

# JSON-escape a string for the request body.
json_str() {
  if command -v python3 >/dev/null 2>&1; then
    python3 -c 'import json, sys; print(json.dumps(sys.argv[1]))' "$1"
  elif command -v jq >/dev/null 2>&1; then
    jq -Rn --arg s "$1" '$s'
  else
    die "python3 or jq is required"
  fi
}

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# Step 1: create the media record and get a presigned upload URL.
BODY="{\"filename\":$(json_str "$FILENAME"),\"content_type\":$(json_str "$CONTENT_TYPE"),\"size_bytes\":$SIZE_BYTES}"
STATUS="$(curl -sS -o "$TMP/create.json" -w '%{http_code}' \
  -X POST "$API_BASE/media" \
  -H "Authorization: Bearer $CREASION_API_KEY" \
  -H "Content-Type: application/json" \
  --data "$BODY")" || die "request to POST /media failed"
if [ "${STATUS:0:1}" != "2" ]; then
  echo "error: POST /media returned HTTP $STATUS" >&2
  cat "$TMP/create.json" >&2
  echo >&2
  exit 1
fi

MEDIA_ID="$(json_get media <"$TMP/create.json")"
UPLOAD_URL="$(json_get upload.url <"$TMP/create.json")"
if [ -z "$MEDIA_ID" ] || [ -z "$UPLOAD_URL" ]; then
  echo "error: POST /media response has no media id or upload.url:" >&2
  cat "$TMP/create.json" >&2
  echo >&2
  exit 1
fi
echo "created: $MEDIA_ID, uploading..." >&2

# Step 2: PUT the bytes. HTTP/1.1 and an empty Expect header avoid
# "100 Continue" and HTTP/2 stalls on large MP4s.
STATUS="$(curl -sS -o "$TMP/put.txt" -w '%{http_code}' \
  --http1.1 --max-time 295 \
  -H "Expect:" \
  -H "Content-Type: $CONTENT_TYPE" \
  -X PUT --upload-file "$FILE" \
  "$UPLOAD_URL")" || die "upload to storage failed or timed out (295 s); try a smaller, compressed MP4"
if [ "${STATUS:0:1}" != "2" ]; then
  echo "error: upload PUT returned HTTP $STATUS" >&2
  cat "$TMP/put.txt" >&2
  echo >&2
  exit 1
fi

# Step 3: confirm the upload.
STATUS="$(curl -sS -o "$TMP/confirm.json" -w '%{http_code}' \
  -X POST "$API_BASE/media/$MEDIA_ID/confirm" \
  -H "Authorization: Bearer $CREASION_API_KEY")" || die "request to confirm $MEDIA_ID failed"
if [ "${STATUS:0:1}" != "2" ]; then
  echo "error: POST /media/$MEDIA_ID/confirm returned HTTP $STATUS" >&2
  cat "$TMP/confirm.json" >&2
  echo >&2
  exit 1
fi

MEDIA_STATUS="$(json_get status <"$TMP/confirm.json")"
if [ "$MEDIA_STATUS" != "ready" ]; then
  echo "error: media $MEDIA_ID status is '${MEDIA_STATUS:-unknown}', expected 'ready':" >&2
  cat "$TMP/confirm.json" >&2
  echo >&2
  exit 1
fi

echo "MEDIA_ID=$MEDIA_ID"
