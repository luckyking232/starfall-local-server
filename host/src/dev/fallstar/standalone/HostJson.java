package dev.fallstar.standalone;

import org.json.JSONException;
import org.json.JSONObject;
import org.json.JSONTokener;

final class HostJson {
    private HostJson() {}

    static JSONObject object(String text) throws JSONException {
        JSONTokener parser = new JSONTokener(text);
        Object value = parser.nextValue();
        if (!(value instanceof JSONObject) || parser.nextClean() != '\0') {
            throw new JSONException("expected a JSON object");
        }
        return (JSONObject) value;
    }

    static String string(JSONObject object, String key) throws JSONException {
        Object value = object.get(key);
        if (!(value instanceof String)) throw new JSONException("expected string field " + key);
        return (String) value;
    }

    static long integer(JSONObject object, String key) throws JSONException {
        Object value = object.get(key);
        if (!(value instanceof Integer) && !(value instanceof Long)) {
            throw new JSONException("expected signed integer field " + key);
        }
        return ((Number) value).longValue();
    }
}
