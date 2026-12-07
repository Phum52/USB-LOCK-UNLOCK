package com.flashlock.flashlock

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.StatFs
import android.os.storage.StorageManager
import android.provider.DocumentsContract
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private var pending: MethodChannel.Result? = null
    private val reqTree = 7001

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.setFlags(WindowManager.LayoutParams.FLAG_SECURE, WindowManager.LayoutParams.FLAG_SECURE)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "flashlock/storage")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "volumes" -> result.success(volumes())
                    "setSecure" -> {
                        val on = call.argument<Boolean>("on") ?: true
                        runOnUiThread {
                            if (on) window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                            else window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        }
                        result.success(null)
                    }
                    "pickTree" -> {
                        pending = result
                        val i = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE)
                        i.addFlags(
                            Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                Intent.FLAG_GRANT_WRITE_URI_PERMISSION or
                                Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION or
                                Intent.FLAG_GRANT_PREFIX_URI_PERMISSION
                        )
                        startActivityForResult(i, reqTree)
                    }
                    "list" -> {
                        val tree = Uri.parse(call.argument<String>("tree"))
                        Thread {
                            try {
                                val r = listTree(tree)
                                runOnUiThread { result.success(r) }
                            } catch (e: Exception) {
                                runOnUiThread { result.error("list", e.message, null) }
                            }
                        }.start()
                    }
                    "read" -> {
                        val uri = Uri.parse(call.argument<String>("uri"))
                        Thread {
                            try {
                                val b = contentResolver.openInputStream(uri)?.use { it.readBytes() }
                                runOnUiThread { result.success(b) }
                            } catch (e: Exception) {
                                runOnUiThread { result.error("read", e.message, null) }
                            }
                        }.start()
                    }
                    "create" -> {
                        val tree = Uri.parse(call.argument<String>("tree"))
                        val name = call.argument<String>("name") ?: "file.flk"
                        val bytes = call.argument<ByteArray>("bytes")
                        Thread {
                            try {
                                val parent = DocumentsContract.buildDocumentUriUsingTree(
                                    tree, DocumentsContract.getTreeDocumentId(tree)
                                )
                                val doc = DocumentsContract.createDocument(
                                    contentResolver, parent, "application/octet-stream", name
                                )
                                if (doc == null || bytes == null) {
                                    runOnUiThread { result.error("create", "cannot create", null) }
                                } else {
                                    contentResolver.openOutputStream(doc, "wt")?.use { it.write(bytes) }
                                    runOnUiThread { result.success(doc.toString()) }
                                }
                            } catch (e: Exception) {
                                runOnUiThread { result.error("create", e.message, null) }
                            }
                        }.start()
                    }
                    else -> result.notImplemented()
                }
            }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == reqTree) {
            val r = pending
            pending = null
            val uri = data?.data
            if (resultCode == RESULT_OK && uri != null) {
                try {
                    contentResolver.takePersistableUriPermission(
                        uri,
                        Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
                    )
                } catch (e: Exception) { }
                r?.success(uri.toString())
            } else {
                r?.success(null)
            }
        }
    }

    private fun listTree(tree: Uri): List<Map<String, Any?>> {
        val out = mutableListOf<Map<String, Any?>>()
        walk(tree, DocumentsContract.getTreeDocumentId(tree), 0, out)
        return out
    }

    private fun walk(tree: Uri, docId: String, depth: Int, out: MutableList<Map<String, Any?>>) {
        val children = DocumentsContract.buildChildDocumentsUriUsingTree(tree, docId)
        val cols = arrayOf(
            DocumentsContract.Document.COLUMN_DOCUMENT_ID,
            DocumentsContract.Document.COLUMN_DISPLAY_NAME,
            DocumentsContract.Document.COLUMN_SIZE,
            DocumentsContract.Document.COLUMN_LAST_MODIFIED,
            DocumentsContract.Document.COLUMN_MIME_TYPE
        )
        contentResolver.query(children, cols, null, null, null)?.use { c ->
            while (c.moveToNext()) {
                val id = c.getString(0)
                val name = c.getString(1) ?: continue
                val mime = c.getString(4)
                if (mime == DocumentsContract.Document.MIME_TYPE_DIR) {
                    if (depth < 3) walk(tree, id, depth + 1, out)
                } else if (name.endsWith(".flk", ignoreCase = true)) {
                    out.add(
                        mapOf(
                            "uri" to DocumentsContract.buildDocumentUriUsingTree(tree, id).toString(),
                            "name" to name,
                            "size" to c.getLong(2),
                            "modified" to c.getLong(3)
                        )
                    )
                }
            }
        }
    }

    private fun volumes(): List<Map<String, Any?>> {
        val sm = getSystemService(Context.STORAGE_SERVICE) as StorageManager
        val out = mutableListOf<Map<String, Any?>>()
        for (v in sm.storageVolumes) {
            if (!v.isRemovable) continue
            if (v.state != Environment.MEDIA_MOUNTED) continue
            val path: String? = if (Build.VERSION.SDK_INT >= 30) {
                v.directory?.path
            } else {
                try { v.javaClass.getMethod("getPath").invoke(v) as String } catch (e: Exception) { null }
            }
            if (path == null) continue
            try {
                val st = StatFs(path)
                out.add(
                    mapOf(
                        "label" to (v.getDescription(this) ?: "USB"),
                        "path" to path,
                        "total" to st.totalBytes,
                        "free" to st.availableBytes,
                        "state" to v.state
                    )
                )
            } catch (e: Exception) { }
        }
        return out
    }
}
