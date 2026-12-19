package com.guneslabs.yaratiko.share;

import android.app.Activity;
import android.content.ContentResolver;
import android.content.ContentValues;
import android.content.Intent;
import android.net.Uri;
import android.os.Environment;
import android.provider.MediaStore;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

import java.io.File;
import java.io.FileInputStream;
import java.io.InputStream;
import java.io.OutputStream;

/**
 * Yaratiko's exports leave the app: a picture goes into the shared gallery
 * (Pictures/Yaratiko), a PDF into Downloads/Yaratiko, and the phone's share
 * menu can send either. MediaStore needs no permission from Android 10 (the
 * game's minimum), so the app asks for none.
 */
public class YaratikoShare extends GodotPlugin {

    public YaratikoShare(Godot godot) {
        super(godot);
    }

    @Override
    public String getPluginName() {
        return "YaratikoShare";
    }

    /** Copies the file into the shared storage. The content uri, or "" if it could not. */
    @UsedByGodot
    public String saveToGallery(String path, String mime) {
        Activity activity = getActivity();
        File file = new File(path);
        if (activity == null || !file.isFile()) {
            return "";
        }
        boolean pdf = "application/pdf".equals(mime);
        ContentValues values = new ContentValues();
        values.put(MediaStore.MediaColumns.DISPLAY_NAME, file.getName());
        values.put(MediaStore.MediaColumns.MIME_TYPE, mime);
        values.put(MediaStore.MediaColumns.RELATIVE_PATH,
                (pdf ? Environment.DIRECTORY_DOWNLOADS : Environment.DIRECTORY_PICTURES) + "/Yaratiko");
        values.put(MediaStore.MediaColumns.IS_PENDING, 1);
        Uri collection = pdf
                ? MediaStore.Downloads.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
                : MediaStore.Images.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY);
        ContentResolver resolver = activity.getContentResolver();
        Uri uri = null;
        try {
            uri = resolver.insert(collection, values);
            if (uri == null) {
                return "";
            }
            try (OutputStream out = resolver.openOutputStream(uri);
                 InputStream in = new FileInputStream(file)) {
                byte[] buffer = new byte[65536];
                int n;
                while ((n = in.read(buffer)) > 0) {
                    out.write(buffer, 0, n);
                }
            }
            values.clear();
            values.put(MediaStore.MediaColumns.IS_PENDING, 0);
            resolver.update(uri, values, null, null);
            return uri.toString();
        } catch (Exception e) {
            if (uri != null) {
                try {
                    resolver.delete(uri, null, null);
                } catch (Exception ignored) {
                }
            }
            return "";
        }
    }

    /** Opens the phone's share menu for a content uri from saveToGallery. */
    @UsedByGodot
    public boolean share(String uri, String mime, String title) {
        final Activity activity = getActivity();
        if (activity == null || uri == null || uri.isEmpty()) {
            return false;
        }
        Intent send = new Intent(Intent.ACTION_SEND);
        send.setType(mime);
        send.putExtra(Intent.EXTRA_STREAM, Uri.parse(uri));
        send.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
        final Intent chooser = Intent.createChooser(send, title);
        chooser.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
        activity.runOnUiThread(new Runnable() {
            @Override
            public void run() {
                try {
                    activity.startActivity(chooser);
                } catch (Exception ignored) {
                }
            }
        });
        return true;
    }
}
