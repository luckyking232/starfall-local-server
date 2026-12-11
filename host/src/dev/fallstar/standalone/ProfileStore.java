package dev.fallstar.standalone;

import android.content.ContentValues;
import android.content.Context;
import android.database.Cursor;
import android.database.sqlite.SQLiteDatabase;
import android.database.sqlite.SQLiteException;
import android.database.sqlite.SQLiteOpenHelper;
import android.util.Log;

import org.json.JSONException;
import org.json.JSONObject;

import java.io.IOException;

final class ProfileStore extends SQLiteOpenHelper {
    private static final String TABLE = "local_profile";
    private final Seed seed;

    interface Seed { JSONObject read() throws Failure; }
    interface Publish { void response(Snapshot state) throws IOException; }

    static final class Failure extends Exception {
        Failure(String code) { super(code); }
    }

    static final class Snapshot {
        final long revision;
        final long session;
        final JSONObject profile;

        Snapshot(long revision, long session, JSONObject profile) {
            this.revision = revision;
            this.session = session;
            this.profile = profile;
        }

        ContentValues values() throws Failure {
            String encoded = profile.toString();
            if (encoded == null) throw new Failure("INVALID_PROFILE");
            ContentValues values = new ContentValues();
            values.put("revision", revision);
            values.put("session", session);
            values.put("profile", encoded);
            return values;
        }
    }

    ProfileStore(Context context, Seed seed) {
        super(context, "standalone-profile.sqlite3", null, 1,
                db -> Log.e(StandaloneApplication.TAG, "Local profile database reported corruption"));
        this.seed = seed;
    }

    @Override public void onCreate(SQLiteDatabase db) {
        db.execSQL("CREATE TABLE " + TABLE + " (slot INTEGER PRIMARY KEY CHECK (slot = 1), "
                + "revision INTEGER NOT NULL CHECK (revision >= 1), session INTEGER NOT NULL CHECK (session >= 0), "
                + "profile TEXT NOT NULL)");
    }

    @Override public void onUpgrade(SQLiteDatabase db, int oldVersion, int newVersion) {
        throw new SQLiteException("Unsupported local profile database upgrade");
    }

    void exchange(String operation, JSONObject profile, long expected, Publish publish) throws IOException, Failure {
        SQLiteDatabase db = getWritableDatabase();
        db.beginTransaction();
        try {
            Snapshot current = read(db);
            Snapshot result = current;
            if (current == null) {
                if (!operation.equals("load")) throw new Failure("PROFILE_UNINITIALIZED");
                result = new Snapshot(1, 0, seed.read());
                ContentValues values = result.values();
                values.put("slot", 1);
                db.insertOrThrow(TABLE, null, values);
            } else if (operation.equals("beginSession")) {
                result = new Snapshot(increment(current.revision), increment(current.session), current.profile);
                update(db, current, result);
            } else if (operation.equals("save")) {
                if (expected != current.revision) throw new Failure("REVISION_CONFLICT");
                result = new Snapshot(increment(current.revision), current.session, profile);
                update(db, current, result);
            }

            // The in-process bridge caller reads only after dispatch returns. A failed
            // response write must leave the transaction uncommitted.
            publish.response(result);
            db.setTransactionSuccessful();
        } finally {
            db.endTransaction();
        }
    }

    private static Snapshot read(SQLiteDatabase db) throws Failure {
        try (Cursor row = db.query(TABLE, new String[] {"revision", "session", "profile"},
                "slot = 1", null, null, null, null)) {
            if (!row.moveToFirst()) return null;
            try {
                return new Snapshot(row.getLong(0), row.getLong(1), HostJson.object(row.getString(2)));
            } catch (JSONException error) {
                throw new Failure("STORAGE_INVALID_PROFILE");
            }
        }
    }

    private static void update(SQLiteDatabase db, Snapshot current, Snapshot replacement) throws Failure {
        int rows = db.update(TABLE, replacement.values(), "slot = 1 AND revision = ?",
                new String[] {Long.toString(current.revision)});
        if (rows != 1) throw new Failure("REVISION_CONFLICT");
    }

    private static long increment(long value) throws Failure {
        if (value == Long.MAX_VALUE) throw new Failure("COUNTER_EXHAUSTED");
        return value + 1;
    }
}
