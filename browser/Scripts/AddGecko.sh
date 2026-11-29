#!/bin/sh

set -eu

GECKO_DIST_BIN="${GECKO_DIST}/bin"
APP_BUNDLE="${TARGET_BUILD_DIR}/${WRAPPER_NAME}"
FRAMEWORKS_DIR="${APP_BUNDLE}/Frameworks"
GECKOVIEW_FW="${FRAMEWORKS_DIR}/GeckoView.framework"
GECKOVIEW_FW_FRAMEWORKS="${GECKOVIEW_FW}/Frameworks"

SIGN_IDENTITY="${EXPANDED_CODE_SIGN_IDENTITY:-}"
if [ "${CODE_SIGNING_ALLOWED:-YES}" = "NO" ] || [ -z "${SIGN_IDENTITY}" ]; then
	SIGN_IDENTITY=-
fi

DEFAULT_THEME_SRC="${SRCROOT}/../engine/firefox/toolkit/mozapps/extensions/default-theme"

mkdir -p "${FRAMEWORKS_DIR}"
mkdir -p "${GECKOVIEW_FW_FRAMEWORKS}"

# copy dylibs and XUL, then sign
cp -fL "${GECKO_DIST_BIN}/"*.dylib "${FRAMEWORKS_DIR}/"
cp -fL "${GECKO_DIST_BIN}/XUL" "${FRAMEWORKS_DIR}/XUL"
FFMPEG_FALLBACK_DYLIB="${SRCROOT}/../support/ffmpeg/libavcodec.63.dylib"
if [ -f "${FFMPEG_FALLBACK_DYLIB}" ]; then
	cp -fL "${FFMPEG_FALLBACK_DYLIB}" "${FRAMEWORKS_DIR}/libavcodec.63.dylib"
fi

for file in "${FRAMEWORKS_DIR}/XUL" "${FRAMEWORKS_DIR}/"*.dylib; do
	if [ -f "${file}" ]; then
		codesign --force --sign "${SIGN_IDENTITY}" --preserve-metadata=identifier,entitlements "${file}"
	fi
done

# copy the rest of the files, excluding the ones we already copied and the test/dev files
rsync -pvtrlL --delete --exclude "XUL" --exclude "*.dylib" --exclude "Test*" --exclude "test_*" --exclude "*_unittest" --exclude ".purgecaches" --exclude ".lldbinit" --exclude ".mkdir.done" --exclude "xpcshell" --exclude "certutil" --exclude "pk12util" --exclude "pingsender" --exclude "plugin-container" "${GECKO_DIST_BIN}/" "${GECKOVIEW_FW_FRAMEWORKS}"

# iOS 12: in-process GPU/WebRender, consolidated processes for 1 GB RAM, and PowerVR Series6 / A7 tuning
MOBILE_JS_PATH="${GECKOVIEW_FW_FRAMEWORKS}/defaults/pref/mobile.js"
if [ -f "${MOBILE_JS_PATH}" ] && ! grep -q 'iOS 12 1 GB RAM' "${MOBILE_JS_PATH}"; then
	cat <<'EOF' >> "${MOBILE_JS_PATH}"

// iOS 12 1 GB RAM / Apple A7 performance & memory tuning
pref("layers.gpu-process.enabled", false);

// Consolidate content, media, and extension processes to avoid multi-helper OOM thrashing on 1 GB RAM
pref("fission.webContentIsolationStrategy", 0);
pref("dom.ipc.processCount", 1);
pref("dom.ipc.processCount.webIsolated", 1);
pref("dom.ipc.keepProcessesAlive.web", 1);
pref("dom.ipc.keepProcessesAlive.privilegedabout", 0);
pref("media.rdd-process.enabled", false);
pref("media.utility-process.enabled", false);
pref("media.cubeb.sandbox", false);
// Run WebExtensions in a dedicated "tab" helper process so JITController auto-enables JIT via reynard_ptrace_jit
// and heavy extensions (e.g. uBlock Origin) do not block the parent UI MainThread on Apple A7.
pref("extensions.webextensions.remote", true);

// WebRender OpenGLES / PowerVR Series6 tuning
pref("gfx.webrender.pbo-uploads", false);
pref("gfx.webrender.batched-texture-uploads", true);
pref("gfx.webrender.program-binary-disk", true);
pref("gfx.webrender.precache-shaders", false);
pref("gfx.webrender.compositor.surface-pool-size", 16);
pref("gfx.webrender.low-quality-pinch-zoom", true);
// Defer content resolution reflows/repaints until pinch ends (OnScaleEnd) so active
// pinch-zoom stays compositor-only on dual-core Apple A7 instead of thrashing reflows
// every 500 ms or continuously via AboutToCheckerboard while zooming out.
pref("apz.scale_repaint_delay_ms", -1);
pref("apz.zoom_animation_duration_ms", 250);
// Enable in-process native OpenGL ES 3.0 WebGL and Accelerated 2D Canvas (avoid ANGLE Metal which requires iOS 13+ / A9+ APIs)
pref("webgl.allow-in-parent", true);
pref("webgl.disable-angle", true);
pref("gfx.canvas.accelerated.allow-in-parent", true);
pref("gfx.canvas.accelerated", true);
pref("gfx.canvas.accelerated.cache-size", 32);
pref("gfx.canvas.accelerated.cache-items", 1024);
pref("gfx.canvas.accelerated.reserve-empty-cache", 8);
pref("dom.webgpu.enabled", false);
pref("dom.webgpu.service-workers.enabled", false);

// Small memory cache + tighter image, media, and SpiderMonkey GC caps for dual-core 1 GB devices
pref("browser.cache.memory.enable", true);
pref("browser.cache.memory.capacity", 8192);
pref("browser.cache.memory.max_entry_size", 2048);
pref("image.mem.max_decoded_image_kb", 16384);
pref("image.mem.surfacecache.max_size_kb", 16384);
pref("media.memory_cache_max_size", 16384);
pref("media.cache_size", 16384);
// Enable VP9 in MediaSource Extensions (defaults to false on mobile) and H.265 in WebCodecs
pref("media.mediasource.vp9.enabled", true);
pref("dom.media.webcodecs.h265.enabled", true);
// Enable bundled FFmpeg (libavcodec) software fallback for codecs/profiles unsupported by Apple A7 VideoToolbox/AudioToolbox
pref("media.ffmpeg.enabled", true);
pref("javascript.options.mem.high_water_mark", 32);
pref("javascript.options.mem.nursery.max_kb", 4096);
pref("javascript.options.mem.gc_allocation_threshold_mb", 8);
pref("javascript.options.mem.gc_high_frequency_small_heap_growth", 120);
pref("javascript.options.mem.gc_high_frequency_large_heap_growth", 115);
pref("javascript.options.mem.gc_low_frequency_heap_growth", 115);
pref("javascript.options.mem.gc_balanced_heap_growth", 120);
pref("javascript.options.mem.gc_max_helper_threads", 2);
pref("javascript.options.mem.gc_parallel_marking", false);
EOF
fi

# default theme missing error fix
mkdir -p "${GECKOVIEW_FW_FRAMEWORKS}/default-theme"
cp -RfL "${DEFAULT_THEME_SRC}/" "${GECKOVIEW_FW_FRAMEWORKS}/default-theme/"
echo "resource default-theme file:default-theme/" >> "${GECKOVIEW_FW_FRAMEWORKS}/chrome.manifest"

# sign the GeckoView.framework
codesign --force --sign "${SIGN_IDENTITY}" "${GECKOVIEW_FW}"
