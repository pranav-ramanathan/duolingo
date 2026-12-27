package dev.pranavr.senda

import java.io.File
import java.io.InputStream
import java.util.zip.ZipInputStream

/** Only the checked archive shipped in the APK is an input. */
internal object SpanishModel {
    const val NAME = "vosk-model-small-es-0.42"
    private val required = listOf(
        "am/final.mdl", "conf/mfcc.conf", "conf/model.conf",
        "graph/Gr.fst", "graph/HCLr.fst", "graph/disambig_tid.int",
        "graph/phones/word_boundary.int", "ivector/final.dubm", "ivector/final.ie",
        "ivector/final.mat", "ivector/global_cmvn.stats", "ivector/online_cmvn.conf",
        "ivector/splice.conf",
    )

    private fun complete(dir: File) = required.all { path ->
        val file = dir.resolve(path)
        file.isFile && file.length() > 0
    }

    @Synchronized
    fun install(parent: File, openArchive: () -> InputStream): File {
        val target = parent.resolve(NAME)
        if (complete(target)) return target

        // A process killed during extraction can only leave an unpublished staging directory.
        val staged = parent.resolve(".$NAME.tmp")
        check(staged.deleteRecursively() && staged.mkdir())
        try {
            ZipInputStream(openArchive().buffered()).use { zip ->
                while (true) {
                    val entry = zip.nextEntry ?: break
                    require(entry.name.startsWith("$NAME/"))
                    if (entry.isDirectory) continue
                    val path = entry.name.removePrefix("$NAME/")
                    require(path in required || path == "README")
                    val file = staged.resolve(path)
                    file.parentFile!!.mkdirs()
                    check(file.createNewFile())
                    file.outputStream().use { zip.copyTo(it, 64 * 1024) }
                }
            }
            check(complete(staged))
            check(target.deleteRecursively() && staged.renameTo(target))
            return target
        } finally {
            staged.deleteRecursively()
        }
    }
}
