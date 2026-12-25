#!/usr/bin/env bash
# Authenticode-sign a Windows PE binary (AbyssalKitchen.exe) using osslsigncode.
#
# Usage:
#   tools/sign_windows.sh <path/to/AbyssalKitchen.exe>
#
# Signing modes:
#   1. Commercial / External CA certificate:
#      - Set WIN_SIGN_PFX=/path/to/cert.pfx (optional WIN_SIGN_PASS=...)
#      - OR set WIN_SIGN_CERT=/path/to/cert.pem and WIN_SIGN_KEY=/path/to/key.pem
#   2. Automatic Primora Studio Self-Signed Authenticode certificate (default):
#      - Stored OUTSIDE the git repository at:
#          ${WIN_SIGN_DIR:-$HOME/.config/abyssal-kitchen/signing}/primora_codesign.{key,crt,pfx,cer}
#      - Generates a 4096-bit RSA X.509v3 Code Signing certificate (10-year validity) if absent.
#
# Copies ONLY the public certificate (`PrimoraStudio-CodeSign.cer`, zero private key)
# into the target executable's output directory.
set -euo pipefail

if [[ $# -ne 1 ]]; then
    echo "Usage: $0 <path/to/AbyssalKitchen.exe>" >&2
    exit 2
fi

exe="$1"
if [[ ! -s "$exe" ]]; then
    echo "ERROR: Target Windows binary not found or empty: $exe" >&2
    exit 1
fi

for tool in osslsigncode openssl python3; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "ERROR: Required tool not found on PATH: $tool" >&2
        exit 1
    fi
done

exe_dir="$(cd "$(dirname "$exe")" && pwd)"
exe_name="$(basename "$exe")"
exe="$exe_dir/$exe_name"

# Confirm valid Windows PE header before touching the binary.
python3 - "$exe" <<'PY'
import sys
from struct import unpack_from
path = sys.argv[1]
with open(path, 'rb') as f:
    head = f.read(4096)
if len(head) < 64 or head[:2] != b'MZ':
    sys.exit(f'ERROR: Not a valid Windows MZ/PE file: {path}')
pe_off, = unpack_from('<I', head, 60)
with open(path, 'rb') as f:
    f.seek(pe_off)
    sig = f.read(6)
if len(sig) < 6 or sig[:4] != b'PE\0\0':
    sys.exit(f'ERROR: Missing PE signature in {path}')
PY

tmp_dir="$(mktemp -d "${TMPDIR:-/tmp}/abyssal-sign-XXXXXXXX")"
trap 'rm -rf -- "$tmp_dir"' EXIT

mode="self-signed"
verify_ca=""
public_cer_src=""
cred_args=()

if [[ -n "${WIN_SIGN_PFX:-}" ]]; then
    if [[ ! -s "$WIN_SIGN_PFX" ]]; then
        echo "ERROR: WIN_SIGN_PFX file not found: $WIN_SIGN_PFX" >&2
        exit 1
    fi
    mode="external-pfx"
    cred_args=(-pkcs12 "$WIN_SIGN_PFX")
    if [[ -n "${WIN_SIGN_PASS:-}" ]]; then
        pass_tmp="$tmp_dir/ext.pass"
        (umask 077 && printf '%s' "$WIN_SIGN_PASS" > "$pass_tmp")
        cred_args+=(-readpass "$pass_tmp")
        openssl pkcs12 -in "$WIN_SIGN_PFX" -clcerts -nokeys -passin "file:$pass_tmp" 2>/dev/null \
            | openssl x509 -outform PEM -out "$tmp_dir/public.cer" 2>/dev/null || true
    else
        cred_args+=(-pass "")
        openssl pkcs12 -in "$WIN_SIGN_PFX" -clcerts -nokeys -passin pass: 2>/dev/null \
            | openssl x509 -outform PEM -out "$tmp_dir/public.cer" 2>/dev/null || true
    fi
    if [[ -s "$tmp_dir/public.cer" ]]; then
        public_cer_src="$tmp_dir/public.cer"
    fi
elif [[ -n "${WIN_SIGN_CERT:-}" || -n "${WIN_SIGN_KEY:-}" ]]; then
    if [[ ! -s "${WIN_SIGN_CERT:-}" || ! -s "${WIN_SIGN_KEY:-}" ]]; then
        echo "ERROR: Both WIN_SIGN_CERT and WIN_SIGN_KEY must point to existing files" >&2
        exit 1
    fi
    mode="external-pem"
    cred_args=(-certs "$WIN_SIGN_CERT" -key "$WIN_SIGN_KEY")
    if [[ -n "${WIN_SIGN_PASS:-}" ]]; then
        pass_tmp="$tmp_dir/ext.pass"
        (umask 077 && printf '%s' "$WIN_SIGN_PASS" > "$pass_tmp")
        cred_args+=(-readpass "$pass_tmp")
    fi
    openssl x509 -in "$WIN_SIGN_CERT" -out "$tmp_dir/public.cer" 2>/dev/null || cp "$WIN_SIGN_CERT" "$tmp_dir/public.cer"
    public_cer_src="$tmp_dir/public.cer"
    verify_ca="$WIN_SIGN_CERT"
else
    mode="self-signed"
    sign_dir="${WIN_SIGN_DIR:-$HOME/.config/abyssal-kitchen/signing}"
    repo_root="$(cd "$(dirname "$0")/.." && pwd)"
    mkdir -p "$sign_dir"
    chmod 700 "$sign_dir"
    sign_dir="$(cd "$sign_dir" && pwd)"
    case "$sign_dir" in
        "$repo_root"|"$repo_root"/*)
            echo "ERROR: WIN_SIGN_DIR must be outside the git repository ($repo_root)" >&2
            exit 1
            ;;
    esac

    key_file="$sign_dir/primora_codesign.key"
    crt_file="$sign_dir/primora_codesign.crt"
    pfx_file="$sign_dir/primora_codesign.pfx"
    cer_file="$sign_dir/primora_codesign.cer"
    pass_file="$sign_dir/primora_codesign.pass"

    if [[ ! -s "$key_file" || ! -s "$crt_file" || ! -s "$pfx_file" || ! -s "$cer_file" || ! -s "$pass_file" ]]; then
        echo "Generating 4096-bit RSA Primora Studio Authenticode certificate in $sign_dir ..."
        ext_cfg="$tmp_dir/codesign_ext.cnf"
        cat > "$ext_cfg" <<'EOF'
[req]
distinguished_name = dn
x509_extensions = v3_codesign
prompt = no

[dn]
CN = Primora Studio
O = Primora Studio
OU = Abyssal Kitchen
C = US

[v3_codesign]
basicConstraints = critical, CA:FALSE
keyUsage = critical, digitalSignature
extendedKeyUsage = critical, codeSigning
subjectKeyIdentifier = hash
authorityKeyIdentifier = keyid, issuer
EOF
        (
            umask 077
            openssl rand -hex 24 > "$pass_file"
            openssl genrsa -out "$key_file" 4096 >/dev/null 2>&1
            chmod 600 "$key_file" "$pass_file"
            openssl req -new -x509 -sha256 -days 3650 \
                -key "$key_file" \
                -config "$ext_cfg" \
                -extensions v3_codesign \
                -out "$crt_file"
            openssl pkcs12 -export \
                -inkey "$key_file" \
                -in "$crt_file" \
                -name "Primora Studio Code Signing" \
                -passout "file:$pass_file" \
                -out "$pfx_file"
            chmod 600 "$pfx_file"
        )
        # Export public-only X.509 PEM .cer (natively supported by Windows & osslsigncode).
        openssl x509 -in "$crt_file" -outform PEM -out "$cer_file"
        chmod 644 "$crt_file" "$cer_file"
    else
        chmod 600 "$key_file" "$pfx_file" "$pass_file"
    fi

    cred_args=(-pkcs12 "$pfx_file" -readpass "$pass_file")
    verify_ca="$crt_file"
    public_cer_src="$cer_file"
fi

# Strip any pre-existing signature cleanly so re-signing is idempotent.
src_in="$exe"
has_sig="$(python3 - "$exe" <<'PY'
import sys
from struct import unpack_from
pe = open(sys.argv[1], 'rb').read()
pe_off, = unpack_from('<I', pe, 60)
opt_off = pe_off + 24
magic, = unpack_from('<H', pe, opt_off)
dd_off = opt_off + (112 if magic == 0x20B else 96)
cert_off, cert_size = unpack_from('<II', pe, dd_off + 4 * 8)
print('1' if (cert_off > 0 and cert_size > 0) else '0')
PY
)"
if [[ "$has_sig" == "1" ]]; then
    src_in="$tmp_dir/unsigned.exe"
    osslsigncode remove-signature -in "$exe" -out "$src_in" >/dev/null 2>&1
fi

tmp_out="$exe_dir/.sign-tmp-$$.exe"
trap 'rm -rf -- "$tmp_dir"; rm -f -- "$tmp_out"' EXIT

tsa_url="${WIN_SIGN_TSA:-http://timestamp.digicert.com}"
tsa_timeout="${WIN_SIGN_TSA_TIMEOUT:-8}"
sign_note=""

tsa_reachable() {
    python3 - "$1" <<'PY'
import socket, sys
from urllib.parse import urlparse
u = urlparse(sys.argv[1])
host = u.hostname
port = u.port or (443 if u.scheme == 'https' else 80)
if not host:
    sys.exit(1)
try:
    with socket.create_connection((host, port), timeout=2.5):
        sys.exit(0)
except OSError:
    sys.exit(1)
PY
}

if [[ "${WIN_SIGN_OFFLINE:-0}" != "1" ]] && tsa_reachable "$tsa_url" && \
   (
       timeout "$tsa_timeout" osslsigncode sign \
           "${cred_args[@]}" \
           -n "Abyssal Kitchen" \
           -i "https://github.com/kaede1003/abyssal-kitchen" \
           -h sha256 \
           -ts "$tsa_url" \
           -in "$src_in" \
           -out "$tmp_out" >"$tmp_dir/sign_tsa.log" 2>&1
   ) 2>/dev/null && \
   [[ -s "$tmp_out" ]]; then
    sign_note="signed (RFC 3161 timestamp: $tsa_url)"
else
    rm -f "$tmp_out"
    osslsigncode sign \
        "${cred_args[@]}" \
        -n "Abyssal Kitchen" \
        -i "https://github.com/kaede1003/abyssal-kitchen" \
        -h sha256 \
        -in "$src_in" \
        -out "$tmp_out" >"$tmp_dir/sign_local.log" 2>&1 || {
            cat "$tmp_dir/sign_local.log" >&2
            exit 1
        }
    sign_note="signed (local timestamp)"
fi

if [[ ! -s "$tmp_out" ]]; then
    echo "ERROR: osslsigncode produced empty output" >&2
    exit 1
fi

# Preserve mode bits and move atomically over target binary.
chmod --reference="$exe" "$tmp_out" 2>/dev/null || chmod 755 "$tmp_out"
mv -f "$tmp_out" "$exe"

# Verify Authenticode signature & PE Certificate Table integrity.
verify_log="$tmp_dir/verify.log"
if [[ -n "$verify_ca" ]]; then
    if ! osslsigncode verify -ignore-cdp -CAfile "$verify_ca" -in "$exe" >"$verify_log" 2>&1; then
        cat "$verify_log" >&2
        exit 1
    fi
else
    if ! osslsigncode verify -ignore-cdp -in "$exe" >"$verify_log" 2>&1; then
        if [[ -n "$public_cer_src" && -s "$public_cer_src" ]] && \
           osslsigncode verify -ignore-cdp -CAfile "$public_cer_src" -in "$exe" >"$verify_log" 2>&1; then
            :
        else
            cat "$verify_log" >&2
            exit 1
        fi
    fi
fi

if ! grep -q "Signature verification: ok" "$verify_log"; then
    cat "$verify_log" >&2
    echo "ERROR: Missing 'Signature verification: ok' confirmation" >&2
    exit 1
fi

cert_bytes="$(python3 - "$exe" <<'PY'
import sys
from struct import unpack_from
pe = open(sys.argv[1], 'rb').read()
pe_off, = unpack_from('<I', pe, 60)
opt_off = pe_off + 24
magic, = unpack_from('<H', pe, opt_off)
dd_off = opt_off + (112 if magic == 0x20B else 96)
cert_off, cert_size = unpack_from('<II', pe, dd_off + 4 * 8)
if cert_off <= 0 or cert_size <= 0 or cert_off + cert_size > len(pe):
    sys.exit('ERROR: Invalid PE DataDirectory[4] Certificate Table')
dw_len, w_rev, w_type = unpack_from('<IHH', pe, cert_off)
if w_type != 0x0002 or dw_len > cert_size:
    sys.exit(f'ERROR: Unexpected WIN_CERTIFICATE type={hex(w_type)} len={dw_len}/{cert_size}')
print(cert_size)
PY
)"

# Copy PUBLIC certificate ONLY into output directory (never private key material).
if [[ -n "$public_cer_src" && -s "$public_cer_src" ]]; then
    if grep -q "PRIVATE KEY" "$public_cer_src"; then
        echo "ERROR: Refusing to export certificate containing PRIVATE KEY!" >&2
        exit 1
    fi
    if ! openssl x509 -in "$public_cer_src" -noout >/dev/null 2>&1; then
        echo "ERROR: Exported public certificate is not a valid X.509 certificate: $public_cer_src" >&2
        exit 1
    fi
    pub_dst="$exe_dir/PrimoraStudio-CodeSign.cer"
    openssl x509 -in "$public_cer_src" -outform PEM -out "$pub_dst"
    chmod 644 "$pub_dst"
fi

echo "SIGN OK  $exe [$mode] — $sign_note · PE Certificate Table ${cert_bytes}B · Signature verification: ok"
