#!/bin/sh

set -eu

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
ROOT_DIR="$(CDPATH= cd -- "$SCRIPT_DIR/../.." && pwd)"
ARCHIVE_DIR="$ROOT_DIR/dist/Reynard.xcarchive"
APP_DIR="$ARCHIVE_DIR/Products/Applications"
XCCONFIG_PATH="$ROOT_DIR/browser/Configuration/Reynard.xcconfig"

FROM_IPA=""
VERSION=""
OUTPUT_PATH="$ROOT_DIR/dist/Reynard-Jailbroken.deb"
IOS_MIN="12.0"
KEEP_SWIFT_CONCURRENCY=false

while [ "$#" -gt 0 ]; do
	case "$1" in
		--from-ipa)
			[ "$#" -ge 2 ] || { echo "Missing value for --from-ipa" >&2; exit 1; }
			FROM_IPA="$2"
			shift 2
			;;
		--version)
			[ "$#" -ge 2 ] || { echo "Missing value for --version" >&2; exit 1; }
			VERSION="$2"
			shift 2
			;;
		--output)
			[ "$#" -ge 2 ] || { echo "Missing value for --output" >&2; exit 1; }
			OUTPUT_PATH="$2"
			shift 2
			;;
		--ios-min)
			[ "$#" -ge 2 ] || { echo "Missing value for --ios-min" >&2; exit 1; }
			IOS_MIN="$2"
			shift 2
			;;
		--keep-swift-concurrency)
			KEEP_SWIFT_CONCURRENCY=true
			shift
			;;
		-h|--help)
			cat <<'EOF'
Usage: create-deb.sh [options]

Options:
  --from-ipa <path>          Package an existing .ipa (works on Linux or macOS)
  --version <ver>            Override Debian package version (default: from Reynard.xcconfig)
  --output <path>            Output .deb path (default: dist/Reynard-Jailbroken.deb)
  --ios-min <ver>            Minimum iOS version for ptrace_jit.c (default: 12.0)
  --keep-swift-concurrency   Skip 0.10.0 libswift_Concurrency.dylib replacement
EOF
			exit 0
			;;
		*)
			echo "Unknown argument: $1" >&2
			exit 1
			;;
	esac
done

if [ -z "$VERSION" ]; then
	if [ -f "$XCCONFIG_PATH" ]; then
		VERSION="$(sed -n 's/^CURRENT_VERSION = //p' "$XCCONFIG_PATH" | head -n 1 | tr -d '[:space:]')"
	fi
	if [ -z "$VERSION" ]; then
		VERSION="0.22.1"
	fi
fi

STAGE_DIR="$(mktemp -d "${TMPDIR:-/tmp}/reynard-deb.XXXXXX")"
cleanup() {
	rm -rf "$STAGE_DIR"
}
trap cleanup EXIT INT TERM

mkdir -p "$STAGE_DIR/Applications" "$STAGE_DIR/DEBIAN"

if [ -n "$FROM_IPA" ]; then
	if [ ! -f "$FROM_IPA" ]; then
		echo "Missing IPA at $FROM_IPA" >&2
		exit 1
	fi

	mkdir -p "$STAGE_DIR/_ipa"
	unzip -q "$FROM_IPA" -d "$STAGE_DIR/_ipa"
	SRC_APP="$(find "$STAGE_DIR/_ipa/Payload" -maxdepth 1 -type d -name '*.app' | head -n 1)"
	if [ -z "$SRC_APP" ]; then
		echo "No .app found in $FROM_IPA" >&2
		exit 1
	fi

	cp -R "$SRC_APP" "$STAGE_DIR/Applications/Reynard.app"
	rm -rf "$STAGE_DIR/_ipa"

	for candidate in jb_ptrace_jit ts_ptrace_jit; do
		if [ -f "$STAGE_DIR/Applications/Reynard.app/$candidate" ]; then
			mkdir -p "$STAGE_DIR/usr/libexec"
			cp "$STAGE_DIR/Applications/Reynard.app/$candidate" "$STAGE_DIR/usr/libexec/reynard_ptrace_jit"
			chmod 0755 "$STAGE_DIR/usr/libexec/reynard_ptrace_jit"
			break
		fi
	done
else
	if [ ! -d "$APP_DIR" ]; then
		echo "Missing archive output at $APP_DIR" >&2
		echo "Run tools/release/build-app.sh first, or pass --from-ipa <path>." >&2
		exit 1
	fi

	APP_PATH="$(find "$APP_DIR" -maxdepth 1 -type d -name '*.app' | head -n 1)"
	if [ -z "$APP_PATH" ]; then
		echo "No .app found in $APP_DIR" >&2
		exit 1
	fi

	cp -R "$APP_PATH" "$STAGE_DIR/Applications/Reynard.app"
	DEST_APP="$STAGE_DIR/Applications/Reynard.app"

	plutil -replace CFBundleIdentifier -string "com.mcpengu1.Reynard" "$DEST_APP/Info.plist"
	if [ -f "$DEST_APP/PlugIns/Reynard Helper.appex/Info.plist" ]; then
		plutil -replace CFBundleIdentifier -string "com.mcpengu1.Reynard.Helper" "$DEST_APP/PlugIns/Reynard Helper.appex/Info.plist"
	fi
	if [ -f "$DEST_APP/PlugIns/OpenIn.appex/Info.plist" ]; then
		plutil -replace CFBundleIdentifier -string "com.mcpengu1.Reynard.OpenIn" "$DEST_APP/PlugIns/OpenIn.appex/Info.plist"
	fi

	CLANG_PATH="$(xcrun --sdk iphoneos --find clang)"
	SDK_PATH="$(xcrun --sdk iphoneos --show-sdk-path)"
	PTRACE_JIT_SRC="$ROOT_DIR/browser/Reynard/JIT/Unsandboxed/ptrace_jit.c"

	mkdir -p "$STAGE_DIR/usr/libexec"
	"$CLANG_PATH" \
		-arch arm64 \
		-isysroot "$SDK_PATH" \
		-miphoneos-version-min="$IOS_MIN" \
		-Os \
		"$PTRACE_JIT_SRC" \
		-o "$DEST_APP/jb_ptrace_jit"

	chmod 0755 "$DEST_APP/jb_ptrace_jit"
	cp "$DEST_APP/jb_ptrace_jit" "$STAGE_DIR/usr/libexec/reynard_ptrace_jit"
	chmod 0755 "$STAGE_DIR/usr/libexec/reynard_ptrace_jit"

	# Chimera jailbreakd preflight only walks LC_LOAD_DYLIB (0x0C) and skips LC_LOAD_WEAK_DYLIB (0x80000018).
	# Promote @rpath/libswift_Concurrency.dylib to LC_LOAD_DYLIB so AMFI trusts it automatically on every launch.
	python3 - \
		"$DEST_APP/Reynard" \
		"$DEST_APP/Frameworks/GeckoView.framework/GeckoView" \
		"$DEST_APP/PlugIns/Reynard Helper.appex/Reynard Helper" \
		"$DEST_APP/PlugIns/OpenIn.appex/OpenIn" <<'PY'
import os, struct, sys

LC_LOAD_DYLIB = 0x0000000C
LC_LOAD_WEAK_DYLIB = 0x80000018
TARGET_DYLIB = b"@rpath/libswift_Concurrency.dylib"

for path in sys.argv[1:]:
    if not os.path.isfile(path):
        continue
    with open(path, "r+b") as fh:
        data = bytearray(fh.read())
        magic = struct.unpack_from("<I", data, 0)[0]
        if magic != 0xFEEDFACF:
            continue
        ncmds = struct.unpack_from("<I", data, 16)[0]
        off = 32
        patched = 0
        for _ in range(ncmds):
            cmd, cmdsize = struct.unpack_from("<II", data, off)
            if cmd == LC_LOAD_WEAK_DYLIB:
                str_off = struct.unpack_from("<I", data, off + 8)[0]
                dylib_name = data[off + str_off : off + cmdsize].split(b"\x00", 1)[0]
                if dylib_name == TARGET_DYLIB:
                    struct.pack_into("<I", data, off, LC_LOAD_DYLIB)
                    patched += 1
            off += cmdsize
        if patched:
            fh.seek(0)
            fh.write(data)
            fh.truncate()
            print(f"Promoted {patched} LC_LOAD_WEAK_DYLIB -> LC_LOAD_DYLIB for {TARGET_DYLIB.decode()} in {path}")
PY

	if [ -d "$DEST_APP/Frameworks/GeckoView.framework" ]; then
		if command -v codesign >/dev/null 2>&1; then
			/usr/bin/codesign --force --sign - "$DEST_APP/Frameworks/GeckoView.framework"
		else
			ldid -Cadhoc -Hsha256 -S "$DEST_APP/Frameworks/GeckoView.framework/GeckoView"
		fi
	fi
	if [ -d "$DEST_APP/PlugIns/OpenIn.appex" ]; then
		if command -v codesign >/dev/null 2>&1; then
			/usr/bin/codesign --force --sign - "$DEST_APP/PlugIns/OpenIn.appex"
		else
			ldid -Cadhoc -Hsha256 -S "$DEST_APP/PlugIns/OpenIn.appex/OpenIn"
		fi
	fi

	ldid -S"$ROOT_DIR/browser/Reynard/JIT/Unsandboxed/ptrace_jit.entitlements" "$DEST_APP/jb_ptrace_jit"
	ldid -S"$ROOT_DIR/browser/Reynard/JIT/Unsandboxed/ptrace_jit.entitlements" "$STAGE_DIR/usr/libexec/reynard_ptrace_jit"
	ldid -S"$ROOT_DIR/browser/Reynard/Entitlements/Reynard.private.entitlements" "$DEST_APP/Reynard"
	if [ -f "$DEST_APP/PlugIns/Reynard Helper.appex/Reynard Helper" ]; then
		ldid -S"$ROOT_DIR/browser/Helper/Entitlements/Reynard-Helper.private.entitlements" "$DEST_APP/PlugIns/Reynard Helper.appex/Reynard Helper"
	fi

	if [ "$KEEP_SWIFT_CONCURRENCY" = false ]; then
		EXPECTED_SWIFT_CONCURRENCY_SHA256="cab2c1c922f659d8d96fb2b4b0717e646dca432895443998beadda9a3532386e"
		TMP_IPA="$STAGE_DIR/Reynard-0.10.0.ipa"
		TMP_CONCURRENCY="$STAGE_DIR/libswift_Concurrency.dylib"
		mkdir -p "$DEST_APP/Frameworks"
		curl --fail --location --silent --show-error --output "$TMP_IPA" \
			"https://github.com/minh-ton/reynard-browser/releases/download/0.10.0/Reynard.ipa"
		unzip -p "$TMP_IPA" "Payload/Reynard.app/Frameworks/libswift_Concurrency.dylib" \
			> "$TMP_CONCURRENCY"
		if command -v shasum >/dev/null 2>&1; then
			ACTUAL_SHA256="$(shasum -a 256 "$TMP_CONCURRENCY" | awk '{print $1}')"
		else
			ACTUAL_SHA256="$(sha256sum "$TMP_CONCURRENCY" | awk '{print $1}')"
		fi
		if [ "$ACTUAL_SHA256" != "$EXPECTED_SWIFT_CONCURRENCY_SHA256" ]; then
			echo "Checksum mismatch for libswift_Concurrency.dylib: expected $EXPECTED_SWIFT_CONCURRENCY_SHA256, got $ACTUAL_SHA256" >&2
			rm -f "$TMP_IPA" "$TMP_CONCURRENCY"
			exit 1
		fi
		mv "$TMP_CONCURRENCY" "$DEST_APP/Frameworks/libswift_Concurrency.dylib"
		chmod 0755 "$DEST_APP/Frameworks/libswift_Concurrency.dylib"
		# Re-sign with ad-hoc SHA-256 flags (0x2) matching XUL/GeckoView so iOS 12 Chimera AMFI accepts it
		if command -v codesign >/dev/null 2>&1; then
			/usr/bin/codesign --force --sign - "$DEST_APP/Frameworks/libswift_Concurrency.dylib"
		else
			ldid -Cadhoc -Hsha256 -S "$DEST_APP/Frameworks/libswift_Concurrency.dylib"
		fi
		rm -f "$TMP_IPA"
	else
		if [ ! -f "$DEST_APP/Frameworks/libswift_Concurrency.dylib" ]; then
			echo "Missing Xcode-embedded libswift_Concurrency.dylib in $DEST_APP/Frameworks/" >&2
			exit 1
		fi
		chmod 0755 "$DEST_APP/Frameworks/libswift_Concurrency.dylib"
		if command -v codesign >/dev/null 2>&1; then
			/usr/bin/codesign --force --sign - "$DEST_APP/Frameworks/libswift_Concurrency.dylib"
		else
			ldid -Cadhoc -Hsha256 -S "$DEST_APP/Frameworks/libswift_Concurrency.dylib"
		fi
	fi
fi

find "$STAGE_DIR/Applications" \( -name '.DS_Store' -o -name '._*' \) -delete

cat > "$STAGE_DIR/DEBIAN/control" <<EOF
Package: com.mcpengu1.reynard
Name: Reynard Browser
Version: $VERSION
Architecture: iphoneos-arm
Depends: firmware (>= 12.0)
Section: Networking
Priority: optional
Maintainer: Reynard iOS 12 Port
Author: MCPEngu1
Homepage: https://github.com/MCPEngu/reynard-browser-ios12
Description: Gecko-based web browser for iOS using Firefox's Gecko engine (Credit to Minh Ton for original his work).
EOF
chmod 0644 "$STAGE_DIR/DEBIAN/control"

cat > "$STAGE_DIR/DEBIAN/postinst" <<'EOF'
#!/bin/sh
set -e

if [ -d /Applications/Reynard.app ]; then
	chown -R root:wheel /Applications/Reynard.app
	[ -f /Applications/Reynard.app/Reynard ] && chmod 0755 /Applications/Reynard.app/Reynard
	[ -f "/Applications/Reynard.app/PlugIns/Reynard Helper.appex/Reynard Helper" ] && \
		chmod 0755 "/Applications/Reynard.app/PlugIns/Reynard Helper.appex/Reynard Helper"
	[ -f "/Applications/Reynard.app/PlugIns/OpenIn.appex/OpenIn" ] && \
		chmod 0755 "/Applications/Reynard.app/PlugIns/OpenIn.appex/OpenIn"
fi

if [ -f /usr/libexec/reynard_ptrace_jit ]; then
	chown root:wheel /usr/libexec/reynard_ptrace_jit
	chmod 6755 /usr/libexec/reynard_ptrace_jit
fi

rm -rf /var/mobile/Containers/Data/Application/*/Library/Caches/Snapshots/com.mcpengu1.Reynard /var/mobile/Library/Caches/Snapshots/com.mcpengu1.Reynard 2>/dev/null || true

if command -v uicache >/dev/null 2>&1; then
	uicache -p /Applications/Reynard.app 2>/dev/null || uicache || true
fi

exit 0
EOF
chmod 0755 "$STAGE_DIR/DEBIAN/postinst"

cat > "$STAGE_DIR/DEBIAN/postrm" <<'EOF'
#!/bin/sh
set -e

case "${1:-}" in
	remove|purge)
		if command -v uicache >/dev/null 2>&1; then
			uicache -u /Applications/Reynard.app 2>/dev/null || uicache || true
		fi
		;;
esac

exit 0
EOF
chmod 0755 "$STAGE_DIR/DEBIAN/postrm"

mkdir -p "$(dirname -- "$OUTPUT_PATH")"
rm -f "$OUTPUT_PATH"

if dpkg-deb --help 2>&1 | grep -q -- '--root-owner-group'; then
	dpkg-deb --root-owner-group -Zgzip -b "$STAGE_DIR" "$OUTPUT_PATH"
else
	dpkg-deb -Zgzip -b "$STAGE_DIR" "$OUTPUT_PATH"
fi

ls -lh "$OUTPUT_PATH"
