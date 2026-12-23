package com.daoban.shiftassistantpro

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.view.View
import androidx.test.core.app.ApplicationProvider
import com.github.takahirom.roborazzi.captureRoboImage
import java.io.File
import org.junit.After
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import org.robolectric.annotation.GraphicsMode

/**
 * 截图探针：Robolectric NATIVE 真实 apply/布局/绘制 + Roborazzi 落 PNG 到
 * `app/build/app/widget-jvm-shots/`（CI 作为 artifact 上传；非 golden 断言，
 * 阻断门禁是 [WidgetJvmGuardTest] 的结构不变量，避免跨平台字体像素假红）。
 *
 * 同时验证：`@GraphicsMode(NATIVE)` 在 Windows 本地与 Linux CI 能出真实笔画（非纯色），
 * 多 `@Config(sdk=...)` 由 [WidgetJvmSdkCompatBase] 覆盖。
 */
@RunWith(RobolectricTestRunner::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(
    sdk = [37],
    fontScale = 1.0f,
    qualifiers = "w360dp-h640dp-xhdpi",
    instrumentedPackages = ["com.daoban.shiftassistantpro"],
)
class WidgetProbeTest {

    private val context: Context get() = ApplicationProvider.getApplicationContext()
    private var widgetId = 15000

    @Before
    fun lockClock() {
        WidgetJvmTestSupport.lockClock()
    }

    @After
    fun tearDown() {
        WidgetJvmTestSupport.resetEnv()
    }

    private fun shot(
        name: String,
        zh: Boolean,
        fontScale: Float,
        variant: WidgetVariant,
        wDp: Int,
        hDp: Int,
        themeMode: String = "system",
        densityQualifier: String = "xhdpi",
    ) {
        WidgetJvmTestSupport.setEnv(fontScale, zh, densityQualifier)
        val snap = WidgetTestFixtures.snapshot(
            context = context, zh = zh, themeMode = themeMode,
        )
        val root = WidgetJvmTestSupport.renderAndLayout(
            context, snap, variant, widgetId++, wDp, hDp,
        )
        val bmp = Bitmap.createBitmap(root.width, root.height, Bitmap.Config.ARGB_8888)
        Canvas(bmp).also { root.draw(it) }
        assertTrue("$name: rendered bitmap has real content", distinctColorCount(bmp) > 8)
        val dir = File(System.getProperty("widget.shot.dir") ?: "build/widget-jvm-shots")
        dir.mkdirs()
        bmp.captureRoboImage(File(dir, "$name.png"))
        val f = File(dir, "$name.png")
        assertTrue("$name: png written", f.length() > 0)
    }

    @Test
    fun todayCardShots() {
        shot("today_zh_f1.0", zh = true, fontScale = 1.0f, variant = WidgetVariant.TODAY, wDp = 351, hDp = 396)
        shot("today_zh_f1.0_260", zh = true, fontScale = 1.0f, variant = WidgetVariant.TODAY, wDp = 260, hDp = 396)
        shot("today_zh_f2.0", zh = true, fontScale = 2.0f, variant = WidgetVariant.TODAY, wDp = 351, hDp = 396)
        shot("today_en_f1.0", zh = false, fontScale = 1.0f, variant = WidgetVariant.TODAY, wDp = 351, hDp = 396)
        shot("today_zh_dark_f1.0", zh = true, fontScale = 1.0f, variant = WidgetVariant.TODAY, wDp = 351, hDp = 396, themeMode = "dark")
    }

    @Test
    fun weekStripShots() {
        shot("week_zh_f1.0", zh = true, fontScale = 1.0f, variant = WidgetVariant.WEEK_STRIP, wDp = 351, hDp = 89)
        shot("week_en_f1.0", zh = false, fontScale = 1.0f, variant = WidgetVariant.WEEK_STRIP, wDp = 351, hDp = 89)
        shot("week_zh_f1.0_260", zh = true, fontScale = 1.0f, variant = WidgetVariant.WEEK_STRIP, wDp = 260, hDp = 89)
    }

    @Test
    fun monthCardShots() {
        shot("month_zh_f1.0", zh = true, fontScale = 1.0f, variant = WidgetVariant.MONTH, wDp = 351, hDp = 498)
        shot("month_en_f1.0", zh = false, fontScale = 1.0f, variant = WidgetVariant.MONTH, wDp = 351, hDp = 498)
        shot("month_zh_f1.0_260", zh = true, fontScale = 1.0f, variant = WidgetVariant.MONTH, wDp = 260, hDp = 498)
    }

    private fun distinctColorCount(bmp: Bitmap): Int {
        val colors = HashSet<Int>()
        var y = 0
        while (y < bmp.height) {
            var x = 0
            while (x < bmp.width) {
                colors.add(bmp.getPixel(x, y))
                x += 7
            }
            y += 7
        }
        return colors.size
    }
}
