import 'dart:convert';
import 'dart:math' as m;
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:webview_flutter/webview_flutter.dart';

final plugin = FlutterLocalNotificationsPlugin();
// Aktif otomatis bila assets/adzan.mp3 ada di repo (lihat workflow).
const bool kCustomAdzan = bool.fromEnvironment('ADZAN');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  tzdata.initializeTimeZones();
  await plugin.initialize(const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher')));
  final a = plugin.resolvePlatformSpecificImplementation<
      AndroidFlutterLocalNotificationsPlugin>();
  await a?.requestNotificationsPermission();
  await a?.requestExactAlarmsPermission();
  runApp(const App());
}

// Waktu sholat (Kemenag: Subuh 20, Isya 18, +2 menit ikhtiyat), sama dengan versi web.
double _fix(double x, double a) => x - a * (x / a).floorToDouble();
double _sin(double x) => m.sin(x * m.pi / 180);
double _cos(double x) => m.cos(x * m.pi / 180);
double _tan(double x) => m.tan(x * m.pi / 180);
const _deg = 180 / m.pi;

Map<String, double> calc(DateTime day, double lat, double lng, double tzh) {
  final dd = (DateTime.utc(day.year, day.month, day.day, 12)
              .millisecondsSinceEpoch -
          946728000000) /
      864e5;
  final g = _fix(357.529 + .98560028 * dd, 360);
  final q = _fix(280.459 + .98564736 * dd, 360);
  final lm = q + 1.915 * _sin(g) + .02 * _sin(2 * g);
  final e = 23.439 - 3.6e-7 * dd;
  final ra = _fix(m.atan2(_cos(e) * _sin(lm), _cos(lm)) * _deg / 15, 24);
  var eq = _fix(q / 15, 24) - ra;
  if (eq > 12) eq -= 24;
  if (eq < -12) eq += 24;
  final dec = m.asin(_sin(e) * _sin(lm)) * _deg;
  final dh = 12 + tzh - lng / 15 - eq;
  const i = 2 / 60;
  double t(double a) =>
      m.acos((-_sin(a) - _sin(lat) * _sin(dec)) / (_cos(lat) * _cos(dec))) *
      _deg /
      15;
  final aa = m.acos((m.sin(m.atan(1 / (1 + _tan((lat - dec).abs())))) -
              _sin(lat) * _sin(dec)) /
          (_cos(lat) * _cos(dec))) *
      _deg /
      15;
  return {
    'subuh': dh - t(20) + i,
    'dzuhur': dh + i,
    'asar': dh + aa + i,
    'maghrib': dh + t(.833) + i,
    'isya': dh + t(18) + i,
  };
}

bool _on(dynamic v) => v == 1 || v == true;

NotificationDetails _details() => NotificationDetails(
      android: AndroidNotificationDetails(
        kCustomAdzan ? 'adzan_custom' : 'adzan',
        'Pengingat Sholat',
        channelDescription: 'Alarm waktu sholat',
        importance: Importance.max,
        priority: Priority.high,
        category: AndroidNotificationCategory.alarm,
        fullScreenIntent: true,
        playSound: true,
        sound: kCustomAdzan
            ? const RawResourceAndroidNotificationSound('adzan')
            : null,
      ),
    );

Future<void> _one(int id, DateTime atUtc, String title, String body) async {
  if (!atUtc.isAfter(DateTime.now().toUtc())) return;
  await plugin.zonedSchedule(
    id,
    title,
    body,
    tz.TZDateTime.from(atUtc, tz.UTC),
    _details(),
    androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
    uiLocalNotificationDateInterpretation:
        UILocalNotificationDateInterpretation.absoluteTime,
  );
}

// Jadwalkan 30 hari ke depan dan simpan daftar waktu untuk widget layar utama.
Future<void> schedule(Map c) async {
  await plugin.cancelAll();
  final lat = (c['lat'] as num).toDouble();
  final lng = (c['lng'] as num).toDouble();
  final tzh = (c['tz'] as num).toDouble();
  final alarm = Map<String, dynamic>.from(c['alarm'] as Map);
  final pre = _on(c['pre']);
  final nowUtc = DateTime.now().toUtc();
  final tzMin = (tzh * 60).round();
  final local = nowUtc.add(Duration(minutes: tzMin));
  const names = {
    'subuh': 'Subuh',
    'dzuhur': 'Dzuhur',
    'asar': 'Asar',
    'maghrib': 'Maghrib',
    'isya': 'Isya'
  };
  final wl = <String>[];
  var id = 1;
  for (var o = 0; o < 30; o++) {
    final day = DateTime.utc(local.year, local.month, local.day + o);
    final t = calc(day, lat, lng, tzh);
    for (final e in names.entries) {
      final mins = (t[e.key]! * 60).round();
      final at = day.add(Duration(minutes: mins - tzMin));
      if (at.isAfter(nowUtc)) wl.add('${e.value}|${at.millisecondsSinceEpoch}');
      if (!_on(alarm[e.key])) continue;
      await _one(id++, at, 'Waktu sholat ${e.value}',
          'Saatnya menunaikan sholat ${e.value}.');
      if (pre) {
        await _one(id++, at.subtract(const Duration(minutes: 10)),
            '10 menit lagi ${e.value}', 'Bersiaplah: wudhu dan menuju sholat.');
      }
    }
  }
  try {
    final p = await SharedPreferences.getInstance();
    await p.setString('krs_widget', '$tzMin;${wl.join(';')}');
  } catch (_) {}
}

Future<void> _queue = Future.value();
void enqueue(Map c) {
  _queue = _queue.then((_) => schedule(c)).catchError((Object _) {});
}

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Kirana Rajin Sholat',
        home: const Home(),
      );
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  late final WebViewController _c;

  Future<void> _gps() async {
    try {
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) {
        p = await Geolocator.requestPermission();
      }
      if (p == LocationPermission.denied ||
          p == LocationPermission.deniedForever) {
        await _c.runJavaScript(
            "flash('Izin lokasi ditolak. Pilih kota dari daftar.')");
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.low,
              timeLimit: Duration(seconds: 20)));
      final tzh = DateTime.now().timeZoneOffset.inMinutes / 60;
      await _c.runJavaScript(
          'onNativeGps(${pos.latitude},${pos.longitude},$tzh)');
    } catch (_) {
      await _c.runJavaScript(
          "flash('Lokasi tidak ditemukan. Pilih kota dari daftar.')");
    }
  }

  @override
  void initState() {
    super.initState();
    _c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0x00000000))
      ..addJavaScriptChannel('KiranaBridge', onMessageReceived: (msg) {
        try {
          enqueue(jsonDecode(msg.message) as Map);
        } catch (_) {}
      })
      ..addJavaScriptChannel('KiranaGps', onMessageReceived: (_) => _gps())
      ..loadFlutterAsset('assets/index.html');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(child: WebViewWidget(controller: _c)),
      );
}
