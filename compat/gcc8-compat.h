/*
 * Force-included into armGBA's C sources (see GCC8_COMPAT in the Makefile).
 *
 * The pinned NextUI toolchain ships GCC 8.3 (needed for its glibc 2.28
 * sysroot), while armGBA is written against newer compilers. This header
 * supplies the two GCC 9+ features armGBA uses, and does nothing on newer
 * compilers or clang.
 */
#ifndef NEXTUI_ARMGBA_GCC8_COMPAT_H
#define NEXTUI_ARMGBA_GCC8_COMPAT_H

#if defined(__GNUC__) && !defined(__clang__) && __GNUC__ < 9

/*
 * __builtin_convertvector (libretro/lcd.c's LCD grid effect): converts a
 * vector to another vector type with the same number of lanes, lane by lane,
 * as a C cast would. GCC 8 can subscript vectors, so the fallback is that
 * loop; at -O2 it is vectorised.
 */
#define __builtin_convertvector(vec, type) \
	(__extension__({ \
		__typeof__(vec) nextui_cv_src_ = (vec); \
		type nextui_cv_dst_; \
		for (unsigned nextui_cv_i_ = 0; \
		     nextui_cv_i_ < sizeof(nextui_cv_dst_) / sizeof(nextui_cv_dst_[0]); \
		     ++nextui_cv_i_) \
			nextui_cv_dst_[nextui_cv_i_] = nextui_cv_src_[nextui_cv_i_]; \
		nextui_cv_dst_; \
	}))

#endif

/*
 * vld1q_u8_x4 (src/video/render-neon.c's sprite renderer): GCC 8's
 * arm_neon.h lacks it for AArch64. It loads 64 consecutive bytes into four
 * registers, which is four single-register loads. The macro renames the call,
 * so it cannot clash with a compiler that does declare it.
 */
#if defined(__aarch64__) && defined(__GNUC__) && !defined(__clang__) && __GNUC__ < 11
#include <arm_neon.h>

static inline uint8x16x4_t nextui_vld1q_u8_x4(const uint8_t* p) {
	uint8x16x4_t r;
	r.val[0] = vld1q_u8(p);
	r.val[1] = vld1q_u8(p + 16);
	r.val[2] = vld1q_u8(p + 32);
	r.val[3] = vld1q_u8(p + 48);
	return r;
}
#define vld1q_u8_x4 nextui_vld1q_u8_x4
#endif

#endif
