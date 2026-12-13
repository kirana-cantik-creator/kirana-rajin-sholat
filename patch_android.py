# Dijalankan CI setelah `flutter create`: izin, receiver, widget layar utama, desugaring, suara adzan.
import glob, os, pathlib, re, shutil

man = pathlib.Path('android/app/src/main/AndroidManifest.xml')
s = man.read_text()
perms = '''<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
    <uses-permission android:name="android.permission.SCHEDULE_EXACT_ALARM"/>
    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>
    <uses-permission android:name="android.permission.VIBRATE"/>
    <uses-permission android:name="android.permission.USE_FULL_SCREEN_INTENT"/>
    <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
    '''
recv = '''<receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver"/>
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
                <action android:name="android.intent.action.QUICKBOOT_POWERON"/>
                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
            </intent-filter>
        </receiver>
        <receiver android:name=".PrayerWidget" android:exported="false">
            <intent-filter>
                <action android:name="android.appwidget.action.APPWIDGET_UPDATE"/>
            </intent-filter>
            <meta-data android:name="android.appwidget.provider" android:resource="@xml/prayer_widget_info"/>
        </receiver>
    '''
s = s.replace('<application', perms + '<application', 1)
s = s.replace('</application>', recv + '</application>', 1)
s = re.sub(r'android:label="[^"]*"', 'android:label="Kirana Rajin Sholat"', s, 1)
man.write_text(s)

# desugaring
g = pathlib.Path('android/app/build.gradle')
if g.exists():
    t = g.read_text()
    t = t.replace('compileOptions {', 'compileOptions {\n        coreLibraryDesugaringEnabled true', 1)
    t += "\ndependencies {\n    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.0.4'\n}\n"
    g.write_text(t)
else:
    g = pathlib.Path('android/app/build.gradle.kts')
    t = g.read_text()
    t = t.replace('compileOptions {', 'compileOptions {\n        isCoreLibraryDesugaringEnabled = true', 1)
    t += '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.0.4")\n}\n'
    g.write_text(t)

# widget layar utama
act = glob.glob('android/app/src/main/kotlin/**/MainActivity.kt', recursive=True)[0]
pkg = re.search(r'package\s+([\w.]+)', open(act).read()).group(1)
kdir = os.path.dirname(act)
res = 'android/app/src/main/res'
for d in ('layout', 'xml', 'drawable', 'raw'):
    os.makedirs(f'{res}/{d}', exist_ok=True)
open(f'{res}/drawable/widget_bg.xml', 'w').write('''<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="rectangle">
    <solid android:color="#0F4C45"/>
    <corners android:radius="20dp"/>
</shape>
''')
open(f'{res}/layout/widget_prayer.xml', 'w').write('''<?xml version="1.0" encoding="utf-8"?>
<LinearLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:id="@+id/wroot" android:layout_width="match_parent" android:layout_height="match_parent"
    android:orientation="vertical" android:gravity="center_vertical" android:padding="14dp"
    android:background="@drawable/widget_bg">
    <TextView android:id="@+id/wlabel" android:layout_width="wrap_content" android:layout_height="wrap_content"
        android:text="Sholat berikutnya" android:textColor="#B7D3CE" android:textSize="11sp"/>
    <TextView android:id="@+id/wname" android:layout_width="wrap_content" android:layout_height="wrap_content"
        android:text="Kirana Rajin Sholat" android:textColor="#FFFFFF" android:textSize="20sp" android:textStyle="bold"/>
    <Chronometer android:id="@+id/wcd" android:layout_width="wrap_content" android:layout_height="wrap_content"
        android:textColor="#E0A33B" android:textSize="22sp" android:textStyle="bold"/>
</LinearLayout>
''')
open(f'{res}/xml/prayer_widget_info.xml', 'w').write('''<?xml version="1.0" encoding="utf-8"?>
<appwidget-provider xmlns:android="http://schemas.android.com/apk/res/android"
    android:minWidth="180dp" android:minHeight="90dp" android:updatePeriodMillis="1800000"
    android:initialLayout="@layout/widget_prayer" android:resizeMode="horizontal|vertical"
    android:widgetCategory="home_screen"/>
''')
open(f'{kdir}/PrayerWidget.kt', 'w').write('''package %s

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.os.Build
import android.os.SystemClock
import android.widget.RemoteViews
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone

class PrayerWidget : AppWidgetProvider() {
    override fun onUpdate(ctx: Context, mgr: AppWidgetManager, ids: IntArray) {
        val raw = ctx.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            .getString("flutter.krs_widget", "") ?: ""
        val now = System.currentTimeMillis()
        var name = ""
        var at = 0L
        var tzMin = 0
        val parts = raw.split(";")
        if (parts.size > 2) {
            tzMin = parts[0].toIntOrNull() ?: 0
            for (p in parts.drop(1)) {
                val kv = p.split("|")
                if (kv.size != 2) continue
                val t = kv[1].toLongOrNull() ?: continue
                if (t > now) { name = kv[0]; at = t; break }
            }
        }
        val launch = ctx.packageManager.getLaunchIntentForPackage(ctx.packageName)
        val pi = PendingIntent.getActivity(ctx, 0, launch,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        for (id in ids) {
            val v = RemoteViews(ctx.packageName, R.layout.widget_prayer)
            if (at > 0) {
                val f = SimpleDateFormat("HH:mm", Locale.US)
                f.timeZone = TimeZone.getTimeZone("GMT")
                v.setTextViewText(R.id.wname, name + " " + f.format(Date(at + tzMin * 60000L)))
                if (Build.VERSION.SDK_INT >= 24) {
                    v.setChronometerCountDown(R.id.wcd, true)
                    v.setChronometer(R.id.wcd, SystemClock.elapsedRealtime() + (at - now), null, true)
                }
            } else {
                v.setTextViewText(R.id.wname, "Buka aplikasi")
            }
            v.setOnClickPendingIntent(R.id.wroot, pi)
            mgr.updateAppWidget(id, v)
        }
    }
}
''' % pkg)

# suara adzan sendiri (opsional): taruh file berlisensi di assets/adzan.mp3
if os.path.exists('assets/adzan.mp3'):
    shutil.copy('assets/adzan.mp3', f'{res}/raw/adzan.mp3')
print('patched', pkg)
