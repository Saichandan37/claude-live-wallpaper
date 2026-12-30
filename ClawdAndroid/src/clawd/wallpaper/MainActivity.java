package clawd.wallpaper;

import android.app.Activity;
import android.app.WallpaperManager;
import android.content.ActivityNotFoundException;
import android.content.ComponentName;
import android.content.Intent;
import android.graphics.Color;
import android.graphics.drawable.GradientDrawable;
import android.os.Bundle;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.SurfaceHolder;
import android.view.SurfaceView;
import android.widget.Button;
import android.widget.FrameLayout;
import android.widget.Toast;

/** Shows Clawd full screen, with a button that opens Android's own "set wallpaper" screen. */
public final class MainActivity extends Activity implements SurfaceHolder.Callback {
    private Painter painter;

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        float dp = getResources().getDisplayMetrics().density;
        SurfaceView view = new SurfaceView(this) {
            @Override public boolean onTouchEvent(MotionEvent e) { painter.touch(e); return true; }
        };
        painter = new Painter(view.getHolder());
        view.getHolder().addCallback(this);

        Button set = new Button(this);
        set.setText(R.string.set);
        set.setAllCaps(false);
        set.setTextSize(17);
        set.setTextColor(Color.BLACK);
        GradientDrawable pill = new GradientDrawable();
        pill.setColor(Color.WHITE);
        pill.setCornerRadius(28 * dp);
        set.setBackground(pill);
        set.setPadding((int) (32 * dp), 0, (int) (32 * dp), 0);
        set.setOnClickListener(v -> choose());

        FrameLayout root = new FrameLayout(this);
        root.addView(view);
        FrameLayout.LayoutParams at = new FrameLayout.LayoutParams(FrameLayout.LayoutParams.WRAP_CONTENT, (int) (56 * dp), Gravity.BOTTOM | Gravity.CENTER_HORIZONTAL);
        at.bottomMargin = (int) (72 * dp);
        root.addView(set, at);
        setContentView(root);
    }

    private void choose() {
        try {
            startActivity(new Intent(WallpaperManager.ACTION_CHANGE_LIVE_WALLPAPER)
                .putExtra(WallpaperManager.EXTRA_LIVE_WALLPAPER_COMPONENT, new ComponentName(this, ClawdService.class)));
        } catch (ActivityNotFoundException e) {
            try { startActivity(new Intent(WallpaperManager.ACTION_LIVE_WALLPAPER_CHOOSER)); }
            catch (ActivityNotFoundException none) { Toast.makeText(this, R.string.unsupported, Toast.LENGTH_LONG).show(); }
        }
    }

    @Override public void surfaceCreated(SurfaceHolder holder) { }
    @Override public void surfaceChanged(SurfaceHolder holder, int format, int width, int height) { painter.resize(width, height); painter.show(true); }
    @Override public void surfaceDestroyed(SurfaceHolder holder) { painter.stop(); }
}
