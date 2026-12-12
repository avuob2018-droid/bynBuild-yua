package com.freeghostx

import androidx.annotation.NonNull
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.StringWriter
import org.jf.baksmali.Baksmali
import org.jf.baksmali.BaksmaliOptions
import org.jf.dexlib2.DexFileFactory
import org.jf.dexlib2.Opcodes
import org.jf.dexlib2.iface.ClassDef

class MainActivity : FlutterActivity() {
    private val channelName = "free_ghost_x/smali"

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                try {
                    val bytes = call.argument<ByteArray>("dex")
                        ?: throw IllegalArgumentException("DEX bytes are missing")
                    val dexFile = File(cacheDir, "ghost_${System.nanoTime()}.dex")
                    dexFile.writeBytes(bytes)
                    try {
                        val parsed = DexFileFactory.loadDexFile(dexFile, Opcodes.getDefault())
                        when (call.method) {
                            "listClasses" -> {
                                val rows = parsed.classes.sortedBy { it.type }.map { cls ->
                                    mapOf(
                                        "type" to cls.type,
                                        "methods" to cls.methods.map { method ->
                                            method.name + "(" +
                                                method.parameters.joinToString("") { it.type } +
                                                ")" + method.returnType
                                        }
                                    )
                                }
                                result.success(rows)
                            }
                            "disassembleClass" -> {
                                val descriptor = call.argument<String>("classDescriptor")
                                    ?: throw IllegalArgumentException("Class descriptor is missing")
                                val cls: ClassDef = parsed.classes.firstOrNull { it.type == descriptor }
                                    ?: throw IllegalArgumentException("Class not found: $descriptor")
                                val writer = StringWriter()
                                val options = BaksmaliOptions()
                                val success = Baksmali.disassembleClass(options, cls, true, writer)
                                if (!success) throw IllegalStateException("baksmali could not disassemble class")
                                result.success(writer.toString())
                            }
                            else -> result.notImplemented()
                        }
                    } finally {
                        dexFile.delete()
                    }
                } catch (t: Throwable) {
                    result.error("SMALI_ERROR", t.message ?: t.javaClass.simpleName, null)
                }
            }
    }
}
