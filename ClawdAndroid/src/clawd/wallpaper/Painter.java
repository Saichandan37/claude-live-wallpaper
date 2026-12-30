package clawd.wallpaper;

import android.graphics.Bitmap;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.graphics.Rect;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import android.view.MotionEvent;
import android.view.SurfaceHolder;

/** Draws the scene onto a surface, 24 times a second, but only while it can be seen. */
final class Painter {
    // Shared, so that the wallpaper goes on where it was. Starts just before the first visitor.
    private static final long BEGAN = SystemClock.uptimeMillis() - 2000;
    private final Handler handler = new Handler(Looper.getMainLooper());
    private final Paint paint = new Paint(); // no filtering: the pixels stay crisp
    private final Rect to = new Rect();
    private final SurfaceHolder holder;
    private final Runnable frame = this::draw;
    private Scene scene;
    private Bitmap bitmap;
    private boolean visible;

    Painter(SurfaceHolder holder) { this.holder = holder; }

    void resize(int width, int height) {
        int k = Math.max(1, Math.round(Math.min(width, height) / 270f)), w = (width + k - 1) / k, h = (height + k - 1) / k;
        scene = new Scene(w, h);
        bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888);
        to.set(0, 0, w * k, h * k);
        draw();
    }

    void show(boolean on) {
        visible = on;
        handler.removeCallbacks(frame);
        if (on) draw();
    }

    void touch(MotionEvent e) {
        if (scene == null) return;
        boolean up = e.getActionMasked() == MotionEvent.ACTION_UP || e.getActionMasked() == MotionEvent.ACTION_CANCEL;
        scene.pointerX = up ? -1 : (double) e.getX() * scene.w / to.width();
        scene.pointerY = up ? -1 : (double) e.getY() * scene.h / to.height();
    }

    void draw() {
        handler.removeCallbacks(frame);
        if (scene == null || !holder.getSurface().isValid()) return;
        scene.render((SystemClock.uptimeMillis() - BEGAN) / 1000.0);
        bitmap.setPixels(scene.px, 0, scene.w, 0, 0, scene.w, scene.h);
        Canvas canvas = null;
        try {
            canvas = holder.lockHardwareCanvas();
            if (canvas != null) canvas.drawBitmap(bitmap, null, to, paint);
        } catch (IllegalStateException | IllegalArgumentException e) {
            // the surface went away between the check and here: the next one draws
        } finally {
            if (canvas != null) holder.unlockCanvasAndPost(canvas);
        }
        if (visible) handler.postDelayed(frame, 1000 / 24);
    }

    void stop() {
        show(false);
        scene = null;
    }
}
