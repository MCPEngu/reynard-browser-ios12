#!/bin/sh

set -euo pipefail

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
ROOT_DIR="$(CDPATH= cd -- "$SCRIPT_DIR/../.." && pwd)"
OUT_DIR="$ROOT_DIR/support/ffmpeg"
OUT_DYLIB="$OUT_DIR/libavcodec.63.dylib"

FFMPEG_VERSION="9.1"
FFMPEG_URL="https://ffmpeg.org/releases/ffmpeg-${FFMPEG_VERSION}.tar.xz"
FFMPEG_SHA256="1a4d394ae63d190a526cd052eb4415c156b5c5e2df37efab41a7de0b8fde2433"

CC="$(xcrun --sdk iphoneos --find clang)"
CXX="$(xcrun --sdk iphoneos --find clang++)"
AR="$(xcrun --sdk iphoneos --find ar)"
RANLIB="$(xcrun --sdk iphoneos --find ranlib)"
STRIP="$(xcrun --sdk iphoneos --find strip)"
SDK_PATH="$(xcrun --sdk iphoneos --show-sdk-path)"

WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/reynard-ffmpeg.XXXXXX")"
cleanup() {
	rm -rf "$WORK_DIR"
}
trap cleanup EXIT INT TERM

TARBALL="$WORK_DIR/ffmpeg-${FFMPEG_VERSION}.tar.xz"
echo "Downloading FFmpeg ${FFMPEG_VERSION}..."
curl --fail --location --silent --show-error --output "$TARBALL" "$FFMPEG_URL"

ACTUAL_SHA256="$(shasum -a 256 "$TARBALL" | awk '{print $1}')"
if [ "$ACTUAL_SHA256" != "$FFMPEG_SHA256" ]; then
	echo "FFmpeg tarball SHA-256 mismatch: expected $FFMPEG_SHA256, got $ACTUAL_SHA256" >&2
	exit 1
fi

tar -xf "$TARBALL" -C "$WORK_DIR"
SRC_DIR="$WORK_DIR/ffmpeg-${FFMPEG_VERSION}"
cd "$SRC_DIR"

./configure \
	--enable-cross-compile \
	--arch=arm64 \
	--target-os=darwin \
	--cc="$CC" \
	--cxx="$CXX" \
	--as="$CC" \
	--ar="$AR" \
	--ranlib="$RANLIB" \
	--strip="$STRIP" \
	--sysroot="$SDK_PATH" \
	--extra-cflags="-arch arm64 -isysroot $SDK_PATH -miphoneos-version-min=12.0 -Os -fPIC" \
	--extra-ldflags="-arch arm64 -isysroot $SDK_PATH -miphoneos-version-min=12.0" \
	--disable-all \
	--disable-everything \
	--disable-autodetect \
	--disable-programs \
	--disable-doc \
	--disable-debug \
	--disable-shared \
	--enable-static \
	--enable-pic \
	--enable-neon \
	--enable-asm \
	--enable-avcodec \
	--enable-avutil \
	--enable-decoder=h264,hevc,aac,aac_latm,mp3,mp3float,ac3,eac3,alac,flac,opus,vorbis,vp8,vp9,mpeg4,h263,mpeg2video,mjpeg,pcm_s16le,pcm_s24le,pcm_s32le,pcm_f32le,pcm_u8,pcm_alaw,pcm_mulaw \
	--enable-parser=h264,hevc,aac,aac_latm,mpegaudio,ac3,flac,opus,vorbis,vp8,vp9,mpeg4video

make -j"$(sysctl -n hw.ncpu)" libavutil/libavutil.a libavcodec/libavcodec.a

mkdir -p "$OUT_DIR"
"$CC" -dynamiclib \
	-arch arm64 \
	-isysroot "$SDK_PATH" \
	-miphoneos-version-min=12.0 \
	-install_name "@rpath/libavcodec.63.dylib" \
	-compatibility_version 63.0.0 \
	-current_version 63.24.100 \
	-Wl,-force_load,libavcodec/libavcodec.a \
	-Wl,-force_load,libavutil/libavutil.a \
	-lm \
	-o "$OUT_DYLIB"

"$STRIP" -x "$OUT_DYLIB"

echo "=== Verifying dylib dependencies ==="
DEPS="$(otool -L "$OUT_DYLIB" | tail -n +2 | awk '{print $1}')"
echo "$DEPS"
for dep in $DEPS; do
	case "$dep" in
		@rpath/libavcodec.63.dylib|/usr/lib/libSystem.B.dylib)
			;;
		*)
			echo "Unexpected dylib dependency: $dep" >&2
			exit 1
			;;
	esac
done

echo "=== Verifying exported FFmpegLibWrapper AV_FUNC_63 symbols ==="
EXPORTS_FILE="$WORK_DIR/exports.txt"
nm -gU "$OUT_DYLIB" | awk '{print $NF}' > "$EXPORTS_FILE"
REQUIRED_SYMS="
_avcodec_version
_avcodec_alloc_context3
_avcodec_find_decoder
_avcodec_find_decoder_by_name
_avcodec_find_encoder
_avcodec_find_encoder_by_name
_avcodec_flush_buffers
_avcodec_open2
_av_parser_init
_av_parser_close
_av_parser_parse2
_avcodec_align_dimensions
_avcodec_send_packet
_avcodec_receive_packet
_avcodec_send_frame
_avcodec_receive_frame
_avcodec_default_get_buffer2
_av_packet_alloc
_av_packet_unref
_av_packet_free
_avcodec_descriptor_get
_avcodec_free_context
_av_log_set_callback
_av_log_set_level
_av_malloc
_av_mallocz
_av_freep
_av_frame_alloc
_av_frame_clone
_av_frame_free
_av_frame_unref
_av_frame_get_buffer
_av_frame_make_writable
_av_image_check_size
_av_image_get_buffer_size
_av_buffer_create
_av_strerror
_av_get_sample_fmt_name
_av_dict_set
_av_dict_free
_av_opt_set
_av_opt_set_double
_av_opt_set_int
_av_channel_layout_default
_av_channel_layout_from_mask
_av_channel_layout_copy
"

MISSING=0
for sym in $REQUIRED_SYMS; do
	if ! grep -Fxq -- "$sym" "$EXPORTS_FILE"; then
		echo "Missing required symbol: $sym" >&2
		MISSING=1
	fi
done
if [ "$MISSING" -ne 0 ]; then
	exit 1
fi

ls -lh "$OUT_DYLIB"
