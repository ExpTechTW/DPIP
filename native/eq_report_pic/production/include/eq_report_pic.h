#ifndef EQ_REPORT_PIC_H
#define EQ_REPORT_PIC_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Opaque renderer. Thread-safe: one pointer may be used from several threads.
   The last error (eqr_last_error) is stored per thread. */
typedef struct EqrRenderer EqrRenderer;

/* Copies font_count TTF buffers in fallback order. The caller keeps the
   input bytes. Returns NULL on failure; see eqr_last_error. */
EqrRenderer *eqr_renderer_new(const uint8_t *const *font_ptrs,
                              const size_t *font_lens, size_t font_count);

/* Releases a renderer from eqr_renderer_new after all calls using it have
   ended. NULL is a no-op. */
void eqr_renderer_free(EqrRenderer *renderer);

/* Map modes. */
#define EQR_MODE_CLUSTER 0u  /* squares: strongest station + station count per group */
#define EQR_MODE_STATIONS 1u /* every station as a circle, strongest on top */
#define EQR_MODE_TOWNS 2u    /* townships coloured by their strongest station */

/* Themes. */
#define EQR_THEME_LIGHT 0u
#define EQR_THEME_DARK 1u

/* Renders UTF-8 report JSON. scale 1.0 is 1920x1080 (max 4.0).
   Returns 0 and sets *out_ptr / *out_len to a PNG the caller must release
   with eqr_bytes_free. Returns -1 on failure (including an unknown mode or
   theme), sets *out_ptr to NULL and *out_len to 0, and records the reason
   for eqr_last_error. */
int32_t eqr_render_png(const EqrRenderer *renderer, const uint8_t *json,
                       size_t json_len, float scale, uint32_t mode,
                       uint32_t theme, uint8_t **out_ptr, size_t *out_len);

/* Releases a PNG buffer from any render entry point. Its lifetime is
   independent of the renderer. Pass the original pointer and length to
   the same library exactly once. NULL is a no-op. */
void eqr_bytes_free(uint8_t *ptr, size_t len);

/* Last error on this thread, NUL-terminated UTF-8, or NULL if none.
   Valid until the next eqr_* call on this thread other than eqr_last_error
   or eqr_abi_info. Do not free it. */
const char *eqr_last_error(void);

/* Library version, a static NUL-terminated string. */
const char *eqr_version(void);

#define EQR_CAP_SHARE_INPUT_V1          (UINT64_C(1) << 0)
#define EQR_CAP_SYNTHETIC_16_9          (UINT64_C(1) << 1)
#define EQR_CAP_SYNTHETIC_4_5           (UINT64_C(1) << 2)
#define EQR_CAP_SYNTHETIC_9_16          (UINT64_C(1) << 3)
#define EQR_CAP_SHARE_INPUT_V2          (UINT64_C(1) << 4)
#define EQR_CAP_PRODUCTION_16_9         (UINT64_C(1) << 8)
#define EQR_CAP_PRODUCTION_4_5          (UINT64_C(1) << 9)
#define EQR_CAP_PRODUCTION_9_16         (UINT64_C(1) << 10) /* v3 only. */
#define EQR_CAP_SHARE_INPUT_V3          (UINT64_C(1) << 11)
#define EQR_CAP_SHARE_INPUT_V3_CWA_LEGACY (UINT64_C(1) << 13)

/* ABI version in the high (major) and low (minor) 16 bits, currently
   0x00010004. The optional out_capabilities must be aligned and writable
   if non-NULL. Writes 0x2F1F in production or 0x3F1F with qa-story-ffi.
   This query leaves eqr_last_error untouched. Compatible additions may bump
   the minor version. Ignore unknown capability bits. ABI versions are
   independent of input schema versions and the crate version returned by
   eqr_version. */
uint32_t eqr_abi_info(uint64_t *out_capabilities);

#define EQR_SHARE_INPUT_VERSION_1       UINT32_C(1)
#define EQR_SHARE_INPUT_VERSION_2       UINT32_C(2)
#define EQR_SHARE_INPUT_VERSION_3       UINT32_C(3)
#define EQR_SHARE_SOURCE_SYNTHETIC      UINT32_C(1)
#define EQR_SHARE_SOURCE_REPORT         UINT32_C(2) /* Reserved in V1. */

#define EQR_SHARE_FORMAT_16_9           UINT32_C(1) /* 1920 x 1080 */
#define EQR_SHARE_FORMAT_4_5            UINT32_C(2) /* 1080 x 1350 */
#define EQR_SHARE_FORMAT_9_16           UINT32_C(3) /* 1080 x 1920 */

#define EQR_SHARE_OK                    0
#define EQR_SHARE_INVALID_ARGUMENT      (-1)
#define EQR_SHARE_UNSUPPORTED_VERSION   (-2)
#define EQR_SHARE_UNSUPPORTED_FEATURE   (-3)
#define EQR_SHARE_LIMIT_EXCEEDED        (-4)
#define EQR_SHARE_INTERNAL              (-5)

/* M0-A1 synthetic test input. Native byte order, 12 bytes, offsets 0/4/8.
   Keep V1 fixed. A future production layout needs a separately advertised
   schema version with explicit length and version dispatch, or a new entry
   point. Keep the V1 report source reserved even when production is added. */
typedef struct EqrShareRenderInputV1 {
    uint32_t schema_version;
    uint32_t source;
    uint32_t format;
} EqrShareRenderInputV1;

/* Renders an opaque synthetic PNG (at most 9 MiB). Input bytes must be
   initialized and readable for input_len during the call. Unaligned input
   is supported. Output slots must be writable, naturally aligned, disjoint
   from each other and from the input, and exclusively writable by this call.
   If either slot is NULL or misaligned, neither is written. Otherwise both
   are first cleared to NULL/0 and populated only on EQR_SHARE_OK.
   Free each successful pair with eqr_bytes_free.

   NULL input, payloads shorter than V1, or unknown source/format IDs return
   INVALID_ARGUMENT. Longer payloads return LIMIT_EXCEEDED. An unknown schema
   at the V1 length returns UNSUPPORTED_VERSION. The reserved report source
   with a valid format returns UNSUPPORTED_FEATURE. Encoder errors and caught
   Rust unwinds return INTERNAL. Aborts, including OOM aborts, and invalid
   memory accesses are outside unwind handling. Success clears the current
   thread's last error, and failure records a diagnostic there. */
int32_t eqr_render_share_png(const void *input, size_t input_len,
                             uint8_t **out_ptr, size_t *out_len);

/* Renders UTF-8 Share Render Input v2 JSON as a 1920x1080 PNG, using a
   live renderer, EQR_MODE_* and EQR_THEME_*. JSON must explicitly declare
   schema_version 2. The supported locale is zh-Hant. The caller owns the
   input and keeps json_len bytes readable throughout this synchronous call
   for lengths in 1..1048576. Larger lengths are rejected before reading JSON.

   Output slots must be writable, naturally aligned, disjoint from each
   other, the input and the renderer, and exclusively writable by this call.
   If either slot is NULL or misaligned, neither is written. Otherwise both
   are cleared to NULL/0 before parsing or rendering. EQR_SHARE_OK transfers
   ownership of the PNG (see eqr_bytes_free) and clears the thread's error.

   NULL or misaligned renderer, NULL or empty JSON, invalid options,
   malformed JSON and invalid fields return INVALID_ARGUMENT. A missing
   or unsupported schema version returns UNSUPPORTED_VERSION. Unsupported
   locale returns UNSUPPORTED_FEATURE. Input bounds return LIMIT_EXCEEDED.
   Rendering or encoding failures and caught Rust unwinds return INTERNAL.
   Failures set eqr_last_error on the calling thread. The caller must supply
   valid memory. Dangling pointers, insufficient storage and aborts,
   including OOM aborts, are outside unwind handling. */
int32_t eqr_render_share_png_v2(const EqrRenderer *renderer,
                                const uint8_t *json, size_t json_len,
                                uint32_t mode, uint32_t theme,
                                uint8_t **out_ptr, size_t *out_len);

/* ABI 1.3 options, 16 bytes in native byte order. Set size to
   sizeof(EqrShareRenderOptions). Use EQR_SHARE_FORMAT_*, EQR_THEME_* and
   EQR_MODE_*. The 4:5 information card ignores a valid map mode. */
typedef struct EqrShareRenderOptions {
    uint32_t size;
    uint32_t format;
    uint32_t theme;
    uint32_t mode;
} EqrShareRenderOptions;

/* Same input, outputs, error handling, and ownership as eqr_render_share_png_v2.
   A non-NULL, aligned options pointer must be readable for the size field,
   and for the whole struct when size matches. Keep it disjoint from the
   output slots. NULL/misaligned options or an unknown format return
   INVALID_ARGUMENT, an unrecognized size returns UNSUPPORTED_VERSION, and
   the reserved 9:16 format returns UNSUPPORTED_FEATURE. */
int32_t eqr_render_share_png_with_options(const EqrRenderer *renderer,
                                         const uint8_t *json, size_t json_len,
                                         const EqrShareRenderOptions *options,
                                         uint8_t **out_ptr, size_t *out_len);

/* ABI 1.4 v3 JSON. Require EQR_CAP_SHARE_INPUT_V3 and the selected production
   format bit. Normalized cwa-legacy (0..7) also requires
   EQR_CAP_SHARE_INPUT_V3_CWA_LEGACY. Formats 1 (16:9) and 3 (9:16) support
   all EQR_MODE_* values.
   Format 2 (4:5) ignores a valid map mode. Format 3 uses the embedded basemap
   and fixed 1080x1920 FULL Story layout. Uses schema_version 3 only and the
   same pointer, ownership, diagnostics and validation contracts as
   eqr_render_share_png_with_options. A v3 map viewport outside the archived
   z8 region returns UNSUPPORTED_FEATURE and sets eqr_last_error() to
   "basemap_coverage_outside_verified_region". Callers may offer format 2
   for the same report. */
int32_t eqr_render_share_png_v3(const EqrRenderer *renderer,
                                const uint8_t *json, size_t json_len,
                                const EqrShareRenderOptions *options,
                                uint8_t **out_ptr, size_t *out_len);

#ifdef __cplusplus
}
#endif

#endif /* EQ_REPORT_PIC_H */
