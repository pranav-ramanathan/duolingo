package dev.pranavr.senda

import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicInteger
import java.util.zip.ZipEntry
import java.util.zip.ZipOutputStream
import org.junit.Assert.*
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class SpanishModelTest {
    @get:Rule val files = TemporaryFolder()
    private val parent get() = files.root
    private val target get() = parent.resolve(SpanishModel.NAME)
    private val entries = listOf(
        "am/final.mdl", "conf/mfcc.conf", "conf/model.conf",
        "graph/Gr.fst", "graph/HCLr.fst", "graph/disambig_tid.int",
        "graph/phones/word_boundary.int", "ivector/final.dubm", "ivector/final.ie",
        "ivector/final.mat", "ivector/global_cmvn.stats", "ivector/online_cmvn.conf",
        "ivector/splice.conf",
    )

    private fun archive(names: List<String> = entries): ByteArray {
        val bytes = ByteArrayOutputStream()
        ZipOutputStream(bytes).use { zip ->
            for (name in names) {
                zip.putNextEntry(ZipEntry("${SpanishModel.NAME}/$name"))
                zip.write(byteArrayOf(1, 2, 3))
                zip.closeEntry()
            }
        }
        return bytes.toByteArray()
    }

    @Test fun concurrentRequestsPublishOnceAndReuseWithoutReopening() {
        val opens = AtomicInteger()
        val pool = Executors.newFixedThreadPool(3)
        try {
            val jobs = List(6) {
                pool.submit<File> {
                    SpanishModel.install(parent) {
                        opens.incrementAndGet()
                        archive().inputStream()
                    }
                }
            }
            for (job in jobs) {
                val dir = job.get()
                assertEquals(target, dir)
                for (path in entries) assertEquals(3L, dir.resolve(path).length())
            }
            assertEquals(1, opens.get())
        } finally {
            pool.shutdownNow()
        }
    }

    @Test fun traversalIncompleteAndTruncatedArchivesNeverPublish() {
        val zip = archive()
        for (bad in listOf(
            archive(entries + "../escape"), archive(entries.dropLast(1)), zip.copyOf(zip.size / 3),
        )) {
            assertThrows(Exception::class.java) { SpanishModel.install(parent) { bad.inputStream() } }
            assertTrue(parent.listFiles()!!.isEmpty())
        }
    }

    @Test fun interruptedInstallAndDamagedCacheAreRetryable() {
        val stage = parent.resolve(".${SpanishModel.NAME}.tmp")
        stage.mkdir()
        stage.resolve("partial").writeText("stale")
        assertThrows(IOException::class.java) { SpanishModel.install(parent) { throw IOException() } }
        assertFalse(stage.exists())
        assertFalse(target.exists())
        SpanishModel.install(parent) { archive().inputStream() }
        target.resolve("am/final.mdl").delete()
        val restored = SpanishModel.install(parent) { archive().inputStream() }
        assertEquals(3L, restored.resolve("am/final.mdl").length())
        assertFalse(stage.exists())
    }
}
