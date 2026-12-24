package com.daoban.shiftassistantpro

import io.flutter.plugin.common.MethodCall
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * `MainActivity.kt` 顶层通道参数解析函数（Dart → 原生）的纯 JVM 用例：
 * `MethodCall` 的 List/Map 形态宽松映射、缺字段默认值与坏条目跳过。
 * 不实例化 `MainActivity`（Robolectric 下无 Flutter 引擎）。
 */
class MainActivityArgsJvmTest {

    private fun call(args: Any?): MethodCall = MethodCall("test", args)

    // ── longArrayArg ─────────────────────────────────────────────────────

    @Test
    fun longArrayArg_mapsIntsAndLongsInOrder() {
        val c = call(mapOf("times" to listOf(1, 2L, 3)))
        assertArrayEquals(longArrayOf(1L, 2L, 3L), longArrayArg(c, "times"))
    }

    @Test
    fun longArrayArg_missingKeyOrNullReturnsEmpty() {
        assertArrayEquals(LongArray(0), longArrayArg(call(mapOf<String, Any?>()), "times"))
        assertArrayEquals(LongArray(0), longArrayArg(call(mapOf("times" to null)), "times"))
        assertArrayEquals(LongArray(0), longArrayArg(call(null), "times"))
    }

    @Test
    fun longArrayArg_skipsNonNumbers() {
        val c = call(mapOf("times" to listOf("x", 5, null, true, 6L)))
        assertArrayEquals(longArrayOf(5L, 6L), longArrayArg(c, "times"))
    }

    // ── intArrayArg ──────────────────────────────────────────────────────

    @Test
    fun intArrayArg_mapsNumbersToInts() {
        val c = call(mapOf("ids" to listOf(7, 8L, 9)))
        assertArrayEquals(intArrayOf(7, 8, 9), intArrayArg(c, "ids"))
    }

    @Test
    fun intArrayArg_missingKeyOrNullReturnsEmpty() {
        assertArrayEquals(IntArray(0), intArrayArg(call(mapOf<String, Any?>()), "ids"))
        assertArrayEquals(IntArray(0), intArrayArg(call(mapOf("ids" to null)), "ids"))
        assertArrayEquals(IntArray(0), intArrayArg(call(null), "ids"))
    }

    @Test
    fun intArrayArg_skipsNonNumbers() {
        val c = call(mapOf("ids" to listOf("x", 3, null, 4L)))
        assertArrayEquals(intArrayOf(3, 4), intArrayArg(c, "ids"))
    }

    // ── alarmSpecs ───────────────────────────────────────────────────────

    @Test
    fun alarmSpecs_mapsAllFields() {
        val raw = listOf(
            mapOf(
                "id" to 10001, "millis" to 1_700_000_000_000L, "label" to "自定义",
                "repeatType" to 3, "hour" to 7, "minute" to 5, "weekdays" to 0b101,
                "detail" to "每天", "repeatTimes" to listOf(1L, 2, 3L),
            )
        )
        val s = alarmSpecs(raw).single()
        assertEquals(10001, s.id)
        assertEquals(1_700_000_000_000L, s.millis)
        assertEquals("自定义", s.label)
        assertEquals(3, s.repeatType)
        assertEquals(7, s.hour)
        assertEquals(5, s.minute)
        assertEquals(0b101, s.weekdays)
        assertEquals("每天", s.detail)
        assertArrayEquals(longArrayOf(1L, 2L, 3L), s.repeatTimes)
    }

    @Test
    fun alarmSpecs_fillsDefaultsForMissingOptionalFields() {
        val s = alarmSpecs(listOf(mapOf("id" to 1, "millis" to 5000L))).single()
        assertEquals("闹钟", s.label)
        assertEquals(0, s.repeatType)
        assertEquals(0, s.hour)
        assertEquals(0, s.minute)
        assertEquals(0, s.weekdays)
        assertNull(s.detail)
        assertArrayEquals(LongArray(0), s.repeatTimes)
    }

    @Test
    fun alarmSpecs_skipsItemsMissingIdOrMillisOrNonMaps() {
        val raw = listOf(
            "not-a-map",
            mapOf("millis" to 1000L),
            mapOf("id" to 2),
            mapOf("id" to 3, "millis" to 3000L),
        )
        val list = alarmSpecs(raw)
        assertEquals(listOf(3), list.map { it.id })
    }

    @Test
    fun alarmSpecs_nullOrEmptyReturnsEmpty() {
        assertTrue(alarmSpecs(null).isEmpty())
        assertTrue(alarmSpecs(emptyList<Any>()).isEmpty())
    }

    @Test
    fun alarmSpecs_acceptsLongIdAndMixedRepeatTimes() {
        val raw = listOf(
            mapOf(
                "id" to 40001L, "millis" to 9_000_000_000L,
                "repeatTimes" to listOf(10, 20L, "bad", null),
            )
        )
        val s = alarmSpecs(raw).single()
        assertEquals(40001, s.id)
        assertEquals(9_000_000_000L, s.millis)
        assertArrayEquals(longArrayOf(10L, 20L), s.repeatTimes)
    }

    @Test
    fun alarmSpecs_nonListRepeatTimesFallsBackToEmpty() {
        val s = alarmSpecs(listOf(mapOf("id" to 1, "millis" to 2L, "repeatTimes" to "oops"))).single()
        assertArrayEquals(LongArray(0), s.repeatTimes)
    }

    // ── quietSpecs ───────────────────────────────────────────────────────

    @Test
    fun quietSpecs_mapsAllFields() {
        val raw = listOf(
            mapOf(
                "id" to 20001, "millis" to 8000L, "title" to "交报告",
                "body" to "今天 17:00", "repeatTimes" to listOf(9L, 10),
            )
        )
        val q = quietSpecs(raw).single()
        assertEquals(20001, q.id)
        assertEquals(8000L, q.millis)
        assertEquals("交报告", q.title)
        assertEquals("今天 17:00", q.body)
        assertArrayEquals(longArrayOf(9L, 10L), q.repeatTimes)
    }

    @Test
    fun quietSpecs_defaultsAndSkipsInvalid() {
        val raw = listOf(
            "bad",
            mapOf("id" to 1),
            mapOf("millis" to 2L),
            mapOf("id" to 20002, "millis" to 5000L),
        )
        val q = quietSpecs(raw).single()
        assertEquals(20002, q.id)
        assertEquals("", q.title)
        assertEquals("", q.body)
        assertArrayEquals(LongArray(0), q.repeatTimes)
    }

    @Test
    fun quietSpecs_nullReturnsEmpty() {
        assertTrue(quietSpecs(null).isEmpty())
        assertTrue(quietSpecs(emptyList<Any>()).isEmpty())
    }

    @Test
    fun quietSpecs_acceptsLongIdAndMillis() {
        val q = quietSpecs(listOf(mapOf("id" to 40002L, "millis" to 9_000_000_000L))).single()
        assertEquals(40002, q.id)
        assertEquals(9_000_000_000L, q.millis)
    }

    // ── rangesArg ────────────────────────────────────────────────────────

    @Test
    fun rangesArg_mapsValidPairs() {
        val raw = listOf(listOf(0, 360), listOf(10000L, 11000L))
        val ranges = rangesArg(raw)
        assertEquals(2, ranges.size)
        assertArrayEquals(intArrayOf(0, 360), ranges[0])
        assertArrayEquals(intArrayOf(10000, 11000), ranges[1])
    }

    @Test
    fun rangesArg_skipsWrongShapesAndNonNumbers() {
        val raw = listOf(
            "bad",
            listOf(1),
            listOf("a", 2),
            listOf(1, "b"),
            listOf(1, 2, 3),
            listOf(5, 6),
        )
        val ranges = rangesArg(raw)
        // 只取前两个元素（多出来的忽略）；少于 2 项 / 含非 Number 的整条丢掉
        assertEquals(2, ranges.size)
        assertArrayEquals(intArrayOf(1, 2), ranges[0])
        assertArrayEquals(intArrayOf(5, 6), ranges[1])
    }

    @Test
    fun rangesArg_nullOrEmptyReturnsEmpty() {
        assertTrue(rangesArg(null).isEmpty())
        assertTrue(rangesArg(emptyList<Any>()).isEmpty())
    }
}
