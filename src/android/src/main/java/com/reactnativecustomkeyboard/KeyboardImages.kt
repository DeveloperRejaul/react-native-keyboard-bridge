package com.reactnativecustomkeyboard

import android.content.Context
import android.net.Uri
import java.io.File
import java.io.FileNotFoundException
import java.util.UUID

/** Images (e.g. key/background photos) copied into private storage so the keyboard can always read them. */
internal object KeyboardImages {
  private fun dir(context: Context) = File(context.filesDir, "keyboard-bg")

  /** Copies a `content://` or `file://` image and returns the copy's `file://` uri. */
  fun persist(context: Context, uri: String): String {
    val out = File(dir(context).apply { mkdirs() }, "${UUID.randomUUID()}.img")
    val input =
        context.contentResolver.openInputStream(Uri.parse(uri)) ?: throw FileNotFoundException(uri)
    input.use { source -> out.outputStream().use { source.copyTo(it) } }
    return Uri.fromFile(out).toString()
  }

  /** Deletes every persisted image whose uri is not in [keep]. */
  fun prune(context: Context, keep: Set<String>) {
    val keepNames = keep.mapNotNull { Uri.parse(it).lastPathSegment }.toSet()
    dir(context).listFiles()?.filter { it.name !in keepNames }?.forEach { it.delete() }
  }
}
