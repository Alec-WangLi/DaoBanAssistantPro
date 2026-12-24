package com.daoban.shiftassistantpro

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * 原生闹钟接收器：AlarmManager 到点触发。
 *
 * 1) 启动前台服务（循环播放铃声 + 震动，后台/锁屏都能响）；
 * 2) 尝试直接拉起全屏响铃界面（App 在前台时生效；锁屏由前台通知的 fullScreenIntent 兜底）；
 * 3) 每天/每周闹钟：用同一 id 自动续排下一次。
 */
class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        handle(context, intent, System.currentTimeMillis())
    }

    /**
     * 接收器主体。`now` 抽成参数只为 JVM 测试能注入固定时钟（生产走上面
     * `onReceive` 的系统墙钟，行为不变）；日志里的「下一跳」也用同一个 `now`。
     */
    internal fun handle(context: Context, intent: Intent, now: Long) {
        val label = intent.getStringExtra("label") ?: "闹钟"
        val detail = intent.getStringExtra("detail")
        val uri = intent.getStringExtra("uri")
        val id = intent.getIntExtra("id", 0)
        val repeatType = intent.getIntExtra("repeatType", 0)
        val hour = intent.getIntExtra("hour", 0)
        val minute = intent.getIntExtra("minute", 0)
        val weekdays = intent.getIntExtra("weekdays", 0)

        // **这一行必须落盘**：用户报「闹钟没响」时，第一件要判断的事就是
        // 「那一刻系统到底有没有把闹钟递过来」。从前它是 `info`（只进 Logcat），
        // 于是报障贴来的日志里一个字都没有 —— 2026-11-17 三星用户那条
        // 「偶发不响」就卡在这里。落盘的三种结果分得开：
        //   · 没有这条 → 系统把闹钟取消了（休眠 / 电池策略 / 被清理）；
        //   · 有这条、没有下一条 → 前台服务没起来（后台启动限制）；
        //   · 有这两条、没有「开始播放」→ 音源问题（见 AlarmSound）。
        //
        // 设备能力那串每个进程只带一次：每行都带会把日志撑满，复制出来看不完。
        val state = AlarmLog.deviceStateOnce(context, "device-state")
        AlarmLog.diagnostic(
            context,
            "AlarmReceiver.onReceive: id=$id label=$label repeatType=$repeatType" +
                (if (state.isEmpty()) "" else " $state")
        )

        // 1) 前台服务：响铃 + 震动
        try {
            val serviceIntent = Intent(context, AlarmRingService::class.java).apply {
                putExtra("id", id)
                putExtra("label", label)
                putExtra("detail", detail)
                putExtra("uri", uri)
            }
            context.startForegroundService(serviceIntent)
            AlarmLog.info(context, "AlarmReceiver: startForegroundService 成功")
        } catch (e: Exception) {
            AlarmLog.error(
                context,
                "AlarmReceiver: startForegroundService 失败: ${e.javaClass.name}: ${e.message}"
            )
        }

        // 2) 尝试直接拉起全屏响铃界面（前台时生效）
        try {
            val launch = Intent(context, MainActivity::class.java)
            launch.addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP
            )
            launch.putExtra("alarm_label", label)
            launch.putExtra("alarm_detail", detail)
            context.startActivity(launch)
            AlarmLog.info(context, "AlarmReceiver: startActivity 成功（直接拉起全屏）")
        } catch (e: Exception) {
            AlarmLog.error(
                context,
                "AlarmReceiver: startActivity 被拒(疑似后台启动限制): ${e.javaClass.name}: ${e.message}"
            )
        }

        // 3) 续排下一次（`now` 由 onReceive 在入口取一次，全程同一时刻）
        // **时刻表驱动（重复待办）优先。** 队首是 Dart 侧按规则算好的下一个触发
        // 时刻 —— 与下面自定义闹钟的 `nextDaily` / `nextWeekly` 是两套，不能混：
        // 重复待办的月末特例、多选星期几、提前提醒的偏移都只在 Dart 侧算得对
        // （Kotlin 侧没有可跑的测试目标）。
        val queue = intent.getLongArrayExtra("repeatTimes") ?: LongArray(0)
        if (repeatType == 3) {
            val pending = AlarmScheduler.nextPending(0L, queue, now)
            if (pending == null) {
                // 队空了：这条重复待办就到这里，落盘清单里那条也要删
                //（留着的话下次重启 BootReceiver 会把它当成「还没到点」再排一遍）。
                AlarmStore.remove(context, id)
            } else {
                AlarmScheduler.schedule(
                    context, id, pending.first, label, uri,
                    repeatType, hour, minute, weekdays, detail, pending.second
                )
            }
            AlarmLog.diagnostic(
                context,
                "AlarmReceiver: 续排完成，下一跳 " +
                    AlarmScheduler.nextDigest(context, now)
            )
            return
        }

        when (repeatType) {
            1 -> {
                val next = AlarmScheduler.nextDaily(now, hour, minute)
                AlarmScheduler.schedule(
                    context, id, next, label, uri, repeatType, hour, minute, weekdays, detail
                )
            }
            2 -> if (weekdays != 0) {
                val next = AlarmScheduler.nextWeekly(now, weekdays, hour, minute)
                AlarmScheduler.schedule(
                    context, id, next, label, uri, repeatType, hour, minute, weekdays, detail
                )
            }
            else -> {
                // 一次性闹钟：响过就没有了，落盘清单里那条也要删 —— 留着的话，
                // 下次重启 BootReceiver 会把它当成「还没到点」再排一遍。
                AlarmStore.remove(context, id)
            }
        }
        // 「App 认为下一条是什么」：这一行和上面那行收着看，就能分清
        // 「系统丢了某条闹钟」与「App 本来就没排它」——2026-11-22 那次缺的正是这个。
        AlarmLog.diagnostic(
            context,
            "AlarmReceiver: 处理完毕，下一跳 " +
                AlarmScheduler.nextDigest(context, now)
        )
    }
}
