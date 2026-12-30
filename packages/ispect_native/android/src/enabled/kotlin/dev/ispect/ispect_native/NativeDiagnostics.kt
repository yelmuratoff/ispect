package dev.ispect.ispect_native

import android.app.ActivityManager
import android.content.Context
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.Process
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlin.concurrent.thread

private const val MAX_EXITS = 16

internal class NativeDiagnostics : FlutterPlugin {
    private var channel: MethodChannel? = null
    private var requests: MethodChannel? = null
    private var logs: MethodChannel? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        requests = NativeRequests.attach(binding.binaryMessenger)
        logs = NativeLogs.attach(binding.binaryMessenger)
        val context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "ispect_native").apply {
            setMethodCallHandler { call, result ->
                if (call.method == "open") open(context, result) else result.notImplemented()
            }
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        channel = null
        requests?.let(NativeRequests::detach)
        requests = null
        logs?.let(NativeLogs::detach)
        logs = null
    }

    private fun open(context: Context, result: MethodChannel.Result) {
        thread {
            val response = runCatching { read(context) }
            Handler(Looper.getMainLooper()).post {
                response.fold(
                    { result.success(it) },
                    { result.error("unavailable", it.javaClass.simpleName, null) },
                )
            }
        }
    }

    private fun read(context: Context): Map<String, Any> {
        val directory = File(context.noBackupFilesDir, "ispect_native").path
        val pid = Process.myPid()
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            return response(directory, pid, false, emptyList())
        }
        val manager = context.getSystemService(ActivityManager::class.java)
        val exits = manager
            .getHistoricalProcessExitReasons(context.packageName, 0, MAX_EXITS)
            .map {
                mapOf(
                    "reason" to it.reason,
                    "status" to it.status,
                    "timestamp" to it.timestamp,
                    "pid" to it.pid,
                    "importance" to it.importance,
                    "description" to it.description,
                )
            }
        return response(directory, pid, ActivityManager.isLowMemoryKillReportSupported(), exits)
    }

    private fun response(
        directory: String,
        pid: Int,
        lowMemoryReported: Boolean,
        exits: List<Map<String, Any?>>,
    ): Map<String, Any> = mapOf(
        "directory" to directory,
        "pid" to pid,
        "lowMemoryReported" to lowMemoryReported,
        "exits" to exits,
    )
}
