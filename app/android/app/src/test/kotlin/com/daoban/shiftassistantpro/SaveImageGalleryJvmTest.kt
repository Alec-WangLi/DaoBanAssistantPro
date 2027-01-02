package com.daoban.shiftassistantpro

import android.content.ContentValues
import android.provider.MediaStore
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

/**
 * 「存相册」（`MainActivity` 的 `saveImageToGallery` 分支，2027-01-02）的纯函数用例：
 *   · [galleryFileName]：去掉路径、把非法字符换成 `_`、空则回落默认名；
 *   · [galleryContentValues]：API 29+ 才带 `RELATIVE_PATH` + `IS_PENDING`，26–28
 *     只有文件名与 MIME。
 *
 * 不实例化 `MainActivity`（没有 Flutter 引擎）；`ContentValues` 是 Android 类，所以
 * 后半段跑 Robolectric，前半段是纯 JVM。
 */
class SaveImageGalleryJvmTest {

    // ── galleryFileName ──────────────────────────────────────────────────

    @Test
    fun galleryFileName_stripsPathSeparatorsAndKeepsBaseName() {
        assertEquals("wechat.png", galleryFileName("dir/sub/wechat.png"))
        assertEquals("wechat.png", galleryFileName("C:\\Users\\x\\wechat.png"))
        assertEquals("wechat.png", galleryFileName("a/b\\c/wechat.png"))
    }

    @Test
    fun galleryFileName_replacesIllegalCharacters() {
        assertEquals("a_b_c.png", galleryFileName("a b:c.png"))
        // `*/?.png` 先按路径取 `?.png`，再把 `?` 换成 `_`。
        assertEquals("_.png", galleryFileName("*/?.png"))
        assertEquals("中文_图.png", galleryFileName("中文 图.png"))
    }

    @Test
    fun galleryFileName_keepsNormalNameUnchanged() {
        assertEquals(
            "shiftassistant-donate-wechat.png",
            galleryFileName("shiftassistant-donate-wechat.png")
        )
    }

    @Test
    fun galleryFileName_emptyOrOnlyDotsFallsBackToDefault() {
        assertEquals(GALLERY_DEFAULT_NAME, galleryFileName(""))
        assertEquals(GALLERY_DEFAULT_NAME, galleryFileName("   "))
        assertEquals(GALLERY_DEFAULT_NAME, galleryFileName("..."))
        assertEquals(GALLERY_DEFAULT_NAME, galleryFileName("dir/"))
        assertEquals(GALLERY_DEFAULT_NAME, galleryFileName("dir/..."))
        // 默认名本身能当文件名用。
        assertEquals("shiftassistant-donate.png", GALLERY_DEFAULT_NAME)
    }
}

/** `galleryContentValues` 的字段按 API 档分叉 —— `ContentValues` 要 Robolectric 才有真实现。 */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [33])
class SaveImageGalleryContentValuesJvmTest {

    @Test
    fun api29Plus_includesRelativePathAndPending() {
        val v = galleryContentValues("wechat.png", "image/png")
        assertEquals("wechat.png", v.getAsString(MediaStore.MediaColumns.DISPLAY_NAME))
        assertEquals("image/png", v.getAsString(MediaStore.MediaColumns.MIME_TYPE))
        assertEquals(
            "Pictures/ShiftAssistantPro",
            v.getAsString(MediaStore.MediaColumns.RELATIVE_PATH)
        )
        // 写入前挂起（IS_PENDING = 1），写完再放开。
        assertEquals("1", v.getAsString(MediaStore.MediaColumns.IS_PENDING))
    }
}

/** API 26–28 那一档：不带 `RELATIVE_PATH` / `IS_PENDING`（老系统不认这两个列）。 */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [26])
class SaveImageGalleryContentValuesLegacyJvmTest {

    @Test
    fun api26To28_hasNoRelativePathOrPending() {
        val v = galleryContentValues("wechat.png", "image/png")
        assertEquals("wechat.png", v.getAsString(MediaStore.MediaColumns.DISPLAY_NAME))
        assertEquals("image/png", v.getAsString(MediaStore.MediaColumns.MIME_TYPE))
        assertFalse(v.containsKey(MediaStore.MediaColumns.RELATIVE_PATH))
        assertFalse(v.containsKey(MediaStore.MediaColumns.IS_PENDING))
        assertTrue(v.size() == 2)
    }
}
