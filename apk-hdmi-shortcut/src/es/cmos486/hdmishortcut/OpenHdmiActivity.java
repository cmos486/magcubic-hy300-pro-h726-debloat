package es.cmos486.hdmishortcut;

import android.app.Activity;
import android.content.ComponentName;
import android.content.Intent;
import android.os.Bundle;

/** Abre la entrada HDMI igual que el selector de fuentes de magcubicos y se cierra. */
public class OpenHdmiActivity extends Activity {
    private static final String INPUT = "HDMI2";

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        Intent i = new Intent();
        i.setComponent(new ComponentName("com.softwinner.awlivetv",
                "com.softwinner.awlivetv.MainActivity"));
        i.putExtra("input_source", INPUT);
        i.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TASK | Intent.FLAG_ACTIVITY_NEW_TASK);
        try {
            startActivity(i);
        } catch (Exception ignored) {
        }
        finish();
    }
}
