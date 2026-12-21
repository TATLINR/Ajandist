package com.tatlinr.ajandist.data

import android.content.Context
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import java.io.File

class PlannerRepository(private val context: Context) {
    private val json = Json {
        prettyPrint = true
        ignoreUnknownKeys = true
        encodeDefaults = true
    }

    private val rootDir: File
        get() = File(context.filesDir, "ajandist").apply { mkdirs() }

    private val notebooksFile: File
        get() = File(rootDir, "notebooks.json")

    private fun notebookFile(id: String): File {
        val dir = if (id == "default") rootDir else File(rootDir, "notebooks/$id").apply { mkdirs() }
        return File(dir, "planner.json")
    }

    fun loadNotebooks(): List<NotebookMeta> {
        return runCatching {
            if (notebooksFile.exists()) {
                val list = json.decodeFromString<List<NotebookMeta>>(notebooksFile.readText())
                if (list.isNotEmpty()) list else listOf(NotebookMeta("default", "Ajandam"))
            } else {
                listOf(NotebookMeta("default", "Ajandam"))
            }
        }.getOrElse { listOf(NotebookMeta("default", "Ajandam")) }
    }

    fun saveNotebooks(list: List<NotebookMeta>) {
        runCatching {
            notebooksFile.writeText(json.encodeToString(list))
        }
    }

    fun loadSnapshot(notebookId: String): PlannerSnapshot {
        val file = notebookFile(notebookId)
        return runCatching {
            if (file.exists()) {
                json.decodeFromString<PlannerSnapshot>(file.readText())
            } else {
                PlannerSnapshot()
            }
        }.getOrElse { PlannerSnapshot() }
    }

    fun saveSnapshot(notebookId: String, snapshot: PlannerSnapshot) {
        runCatching {
            notebookFile(notebookId).writeText(json.encodeToString(snapshot))
        }
    }
}
