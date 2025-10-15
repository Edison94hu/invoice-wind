#!/usr/bin/env bash
# Quick test helper for the n8n invoice OCR webhook.

set -euo pipefail

DEFAULT_URL="https://n8n.eds-data.com/webhook-test/invoice-ocr"

usage() {
    cat <<'EOF'
Usage: test_n8n_invoice_ocr.sh --file <image_path> [--url <endpoint>] [--name <filename>]

Options:
  -f, --file       Path to the invoice image (jpg/png/pdf converted to image).
  -u, --url        Webhook endpoint (default: https://n8n.eds-data.com/webhook-test/invoice-ocr).
  -n, --name       Filename sent to the service (defaults to the basename of --file).
  -h, --help       Show this help message.

Example:
  ./scripts/test_n8n_invoice_ocr.sh --file invoice.jpg
EOF
}

IMAGE_PATH=""
ENDPOINT="$DEFAULT_URL"
FILENAME=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        -f|--file)
            IMAGE_PATH="$2"
            shift 2
            ;;
        -u|--url)
            ENDPOINT="$2"
            shift 2
            ;;
        -n|--name)
            FILENAME="$2"
            shift 2
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "Unknown option: $1" >&2
            usage
            exit 1
            ;;
    esac
done

if [[ -z "$IMAGE_PATH" ]]; then
    echo "Error: --file is required." >&2
    usage
    exit 1
fi

if [[ ! -f "$IMAGE_PATH" ]]; then
    echo "Error: file not found: $IMAGE_PATH" >&2
    exit 1
fi

if [[ -z "$FILENAME" ]]; then
    FILENAME="$(basename "$IMAGE_PATH")"
fi

for cmd in base64 curl python3; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        echo "Error: required command '$cmd' not found in PATH." >&2
        exit 1
    fi
done

payload_file="$(mktemp)"
trap 'rm -f "$payload_file"' EXIT

# Encode the image to base64 and remove newlines
echo "Encoding image to base64..."
image_base64="$(base64 -i "$IMAGE_PATH" | tr -d '\n')"

if [[ -z "$image_base64" ]]; then
    echo "Error: Failed to encode image to base64" >&2
    exit 1
fi

# Set environment variable for Python
export IMAGE_BASE64="$image_base64"

# Create the JSON payload using Python
python3 - "$FILENAME" <<PY >"$payload_file"
import json
import sys
import os
from datetime import datetime

filename = sys.argv[1]
image_base64 = os.environ.get('IMAGE_BASE64', '')

if not image_base64:
    sys.exit("Error: IMAGE_BASE64 environment variable not set")

payload = {
    "image_base64": image_base64,
    "filename": filename,
    "metadata": {
        "source": "mac-cli-test",
        "timestamp": datetime.utcnow().isoformat() + "Z"
    }
}

json.dump(payload, sys.stdout, ensure_ascii=False)
PY

echo ">> Sending request to ${ENDPOINT}"
echo ">> Using file ${IMAGE_PATH} (as ${FILENAME})"

response_file="$(mktemp)"
trap 'rm -f "$payload_file" "$response_file"' EXIT

curl_status="$(curl -sS -o "$response_file" -w "%{http_code}" \
    -H "Content-Type: application/json" \
    -X POST "$ENDPOINT" \
    --data-binary "@$payload_file")" || {
    echo "Error: curl command failed." >&2
    exit 1
}

http_status="${curl_status##*$'\n'}"
body="$(cat "$response_file")"

echo "HTTP Status: $http_status"

if command -v python3 >/dev/null 2>&1; then
    if ! python3 -c "import json,sys; print(json.dumps(json.loads(sys.stdin.read()), indent=2, ensure_ascii=False))" <<<"$body"; then
        echo "$body"
    fi
else
    echo "$body"
fi
