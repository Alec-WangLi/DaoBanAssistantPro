package com.daoban.shiftassistantpro

import android.content.Context
import androidx.test.core.app.ApplicationProvider
import org.junit.After
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

/**
 * 一次性历史清扫的触发条件护栏（API 30 模拟器崩溃复盘）。
 *
 * 背景：盲扫两万多号 id 原先用 `FLAG_UPDATE_CURRENT` 查询，会为不存在的 id 也
 * 新建 PendingIntent + Binder 代理；API 30 调试包在 BinderProxy.ProxyMap 超限时
 * 直接 AssertionError 崩进程。修法有两半：
 *  1. 盲查改用 `FLAG_NO_CREATE`（只查不建，见 MainActivity / AlarmScheduler）；
 *  2. 全新安装直接记成已扫、连查都不查（[AlarmStore.legacySweepDone]）。
 * 这里钉住第 2 半的判断：全新安装（首次安装 == 最后更新）才跳过；升级上来的
 * 旧安装仍要扫一次，扫完记标记后不再扫。
 */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [33])
class AlarmLegacySweepTest {

    private val context: Context get() = ApplicationProvider.getApplicationContext()

    @Before
    fun clearPrefs() {
        prefs().edit().clear().commit()
    }

    @After
    fun clearPrefsAfter() {
        prefs().edit().clear().commit()
    }

    private fun prefs() =
        context.getSharedPreferences("alarm_store", Context.MODE_PRIVATE)

    @Test
    fun freshInstall_onlyWhenFirstInstallEqualsLastUpdate() {
        assertTrue(
            AlarmStore.isFreshInstall(1_700_000_000_000L, 1_700_000_000_000L)
        )
        assertFalse(
            "更新过一次（哪怕只差 1ms）就是升级上来的，不能当全新安装",
            AlarmStore.isFreshInstall(1_700_000_000_000L, 1_700_000_000_001L)
        )
        assertFalse(
            "读不到安装时间（0）按非全新安装处理，照常扫",
            AlarmStore.isFreshInstall(0L, 0L)
        )
        assertFalse(AlarmStore.isFreshInstall(0L, 1_700_000_000_000L))
    }

    @Test
    fun freshInstall_marksSweptWithoutSweeping() {
        assertFalse(AlarmStore.legacySwept(context))
        assertTrue(AlarmStore.legacySweepDone(context, freshInstall = true))
        assertTrue("全新安装也要落标记，后续启动不再查", AlarmStore.legacySwept(context))
    }

    @Test
    fun upgrade_stillNeedsSweepUntilMarked() {
        assertFalse(
            "升级上来的旧安装必须返回 false（还没扫）",
            AlarmStore.legacySweepDone(context, freshInstall = false)
        )
        assertFalse(AlarmStore.legacySwept(context))
        AlarmStore.markLegacySwept(context)
        assertTrue(
            "扫完记了标记就不再扫",
            AlarmStore.legacySweepDone(context, freshInstall = false)
        )
    }
}
