package com.safezonear.data

import android.content.Context
import androidx.room.Dao
import androidx.room.Database
import androidx.room.Entity
import androidx.room.PrimaryKey
import androidx.room.Query
import androidx.room.Room
import androidx.room.RoomDatabase
import androidx.room.Upsert

/** A saved room: the columns lists sort by, and the room itself as JSON. */
@Entity(tableName = "spaces")
data class SpaceRow(@PrimaryKey val id: String, val name: String, val updatedAt: Long, val payload: String)

/** Whether one task of the home checklist is done. The tasks' text lives in code. */
@Entity(tableName = "checklist")
data class ChecklistRow(@PrimaryKey val taskId: String, val updatedAt: Long)

@Dao
interface SpaceDao {
    @Query("SELECT * FROM spaces ORDER BY updatedAt DESC")
    suspend fun all(): List<SpaceRow>

    @Upsert
    suspend fun save(row: SpaceRow)

    @Query("DELETE FROM spaces WHERE id = :id")
    suspend fun delete(id: String)

    @Query("DELETE FROM spaces")
    suspend fun deleteAll()
}

@Dao
interface ChecklistDao {
    @Query("SELECT taskId FROM checklist")
    suspend fun done(): List<String>

    @Upsert
    suspend fun markDone(row: ChecklistRow)

    @Query("DELETE FROM checklist WHERE taskId = :id")
    suspend fun markUndone(id: String)

    @Query("DELETE FROM checklist")
    suspend fun reset()
}

@Database(entities = [SpaceRow::class, ChecklistRow::class], version = 1)
abstract class AppDatabase : RoomDatabase() {
    abstract fun spaces(): SpaceDao
    abstract fun checklist(): ChecklistDao

    companion object {
        fun open(context: Context, inMemory: Boolean = false): AppDatabase =
            if (inMemory) Room.inMemoryDatabaseBuilder(context, AppDatabase::class.java).build()
            else Room.databaseBuilder(context, AppDatabase::class.java, "safezone.db").build()
    }
}
