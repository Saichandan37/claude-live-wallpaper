package clawd.wallpaper;

import android.service.wallpaper.WallpaperService;
import android.view.MotionEvent;
import android.view.SurfaceHolder;

/** The live wallpaper. */
public final class ClawdService extends WallpaperService {
    @Override public Engine onCreateEngine() { return new ClawdEngine(); }

    private final class ClawdEngine extends Engine {
        private Painter painter;

        @Override public void onCreate(SurfaceHolder holder) {
            super.onCreate(holder);
            setTouchEventsEnabled(true); // Clawd watches the finger
            painter = new Painter(holder);
        }
        @Override public void onSurfaceChanged(SurfaceHolder holder, int format, int width, int height) {
            super.onSurfaceChanged(holder, format, width, height);
            painter.resize(width, height);
        }
        @Override public void onSurfaceRedrawNeeded(SurfaceHolder holder) { painter.draw(); }
        @Override public void onVisibilityChanged(boolean visible) { painter.show(visible); }
        @Override public void onTouchEvent(MotionEvent e) { painter.touch(e); }
        @Override public void onSurfaceDestroyed(SurfaceHolder holder) { painter.stop(); super.onSurfaceDestroyed(holder); }
        @Override public void onDestroy() { painter.stop(); super.onDestroy(); }
    }
}
