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
pref("gfx.webrender.program-binary-disk", false);
pref("gfx.webrender.precache-shaders", false);
pref("gfx.webrender.compositor.surface-pool-size", 8);
pref("gfx.webrender.picture-tile-width", 512);
pref("gfx.webrender.picture-tile-height", 512);
pref("gfx.webrender.max-shared-surface-size", 1024);
pref("gfx.webrender.trim-paused-renderers.mode", 2);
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
pref("gfx.canvas.accelerated.cache-size", 16);
pref("gfx.canvas.accelerated.cache-items", 512);
pref("gfx.canvas.accelerated.reserve-empty-cache", 8);
pref("dom.webgpu.enabled", false);
pref("dom.webgpu.service-workers.enabled", false);

// Small memory cache + tighter image, media, thread-pool, and SpiderMonkey GC caps for dual-core 1 GB devices
pref("layout.css.stylo-threads", 2);
pref("dom.workers.maxPerDomain", 8);
pref("dom.ipc.processPrelaunch.enabled", false);
pref("browser.sessionhistory.max_total_viewers", 1);
pref("browser.cache.memory.enable", true);
pref("browser.cache.memory.capacity", 12288);
pref("browser.cache.memory.max_entry_size", 4096);
pref("browser.cache.disk.smart_size.enabled", false);
pref("browser.cache.disk.capacity", 32768);
pref("browser.cache.disk.max_entry_size", 4096);
pref("image.mem.max_decoded_image_kb", 16384);
pref("image.mem.surfacecache.max_size_kb", 16384);
pref("image.mem.surfacecache.min_expiration_ms", 15000);
pref("image.mem.surfacecache.discard_factor", 2);
pref("image.downscale-during-decode.enabled", true);
pref("media.memory_cache_max_size", 16384);
pref("media.cache_size", 16384);
// Enable VP9 in MediaSource Extensions (defaults to false on mobile) and H.265 in WebCodecs
pref("media.mediasource.vp9.enabled", true);
pref("dom.media.webcodecs.h265.enabled", true);
// Enable bundled FFmpeg (libavcodec) software fallback for codecs/profiles unsupported by Apple A7 VideoToolbox/AudioToolbox
pref("media.ffmpeg.enabled", true);
pref("media.hardware-video-decoding.enabled", true);
// Balanced SpiderMonkey GC thresholds (stop continuous GC thrashing on modern JS while staying safe under 320 MB helper Jetsam)
pref("javascript.options.mem.high_water_mark", 64);
pref("javascript.options.mem.nursery.max_kb", 8192);
pref("javascript.options.mem.gc_allocation_threshold_mb", 16);
pref("javascript.options.mem.gc_high_frequency_small_heap_growth", 180);
pref("javascript.options.mem.gc_high_frequency_large_heap_growth", 140);
pref("javascript.options.mem.gc_low_frequency_heap_growth", 150);
pref("javascript.options.mem.gc_balanced_heap_growth", 150);
pref("javascript.options.mem.gc_incremental_slice_ms", 5);
pref("javascript.options.mem.gc_compacting", true);
pref("javascript.options.mem.gc_max_helper_threads", 1);
pref("javascript.options.mem.gc_parallel_marking", false);

// Faster initial paint, WebRender PowerVR G6430 partial present, network & background throttling
pref("nglayout.initialpaint.delay", 0);
pref("nglayout.initialpaint.delay_in_oopif", 0);
pref("content.notify.interval", 100000);
pref("content.notify.ontimer", true);
pref("gfx.webrender.allow-partial-present-buffer-age", true);
pref("gfx.webrender.max-partial-present-rects", 1);
pref("gfx.webrender.batches.lookback", 10);
pref("gfx.webrender.quality.force-subpixel-aa-where-possible", false);
pref("dom.min_background_timeout_value", 5000);
pref("dom.timeout.throttling_delay", 5000);
pref("dom.ipc.processPriorityManager.backgroundUsesEcoQoS", true);
pref("network.http.http3.enable", false);
pref("network.predictor.enabled", false);
pref("network.prefetch-next", false);
pref("network.http.max-persistent-connections-per-server", 6);
pref("network.buffer.cache.size", 32768);
pref("network.buffer.cache.count", 24);
pref("network.http.pacing.requests.enabled", false);

// Disable desktop telemetry, experiments, ML & SafeBrowsing background bloat (preserves Tracking Protection & Add-ons)
pref("toolkit.telemetry.enabled", false);
pref("toolkit.telemetry.unified", false);
pref("toolkit.telemetry.archive.enabled", false);
pref("toolkit.telemetry.reportingpolicy.firstRun", false);
pref("datareporting.healthreport.uploadEnabled", false);
pref("datareporting.policy.dataSubmissionEnabled", false);
pref("datareporting.usage.uploadEnabled", false);
pref("telemetry.fog.init_on_shutdown", false);
pref("app.normandy.enabled", false);
pref("app.shield.optoutstudies.enabled", false);
pref("messaging-system.rsexperimentloader.enabled", false);
pref("browser.ping-centre.telemetry", false);
pref("browser.discovery.enabled", false);
pref("dom.private-attribution.submission.enabled", false);
pref("captchadetection.enabled", false);
pref("browser.safebrowsing.malware.enabled", false);
pref("browser.safebrowsing.phishing.enabled", false);
pref("browser.safebrowsing.downloads.enabled", false);
pref("browser.safebrowsing.downloads.remote.enabled", false);
pref("browser.translations.enable", false);
pref("browser.ml.enable", false);
pref("browser.ml.chat.enabled", false);
pref("services.settings.poll_interval", 604800);
EOF
fi

# default theme missing error fix
mkdir -p "${GECKOVIEW_FW_FRAMEWORKS}/default-theme"
cp -RfL "${DEFAULT_THEME_SRC}/" "${GECKOVIEW_FW_FRAMEWORKS}/default-theme/"
echo "resource default-theme file:default-theme/" >> "${GECKOVIEW_FW_FRAMEWORKS}/chrome.manifest"

# sign the GeckoView.framework
codesign --force --sign "${SIGN_IDENTITY}" "${GECKOVIEW_FW}"
