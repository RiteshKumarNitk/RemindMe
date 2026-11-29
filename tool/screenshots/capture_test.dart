// Screenshot harness: renders every screen of the app with realistic seeded
// data and writes PNGs to `screenshots/<label>/`.
//
// Run from the package root:
//   flutter test tool/screenshots/capture_test.dart --dart-define=SHOT_LABEL=before
// Options: --dart-define=SHOT_ONLY=05,07   (only those screens)
//          --dart-define=SHOT_DARK=true    (dark theme)
//
// It lives outside `test/` so it is not part of the normal `flutter test` run.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medireminder/app.dart';
import 'package:medireminder/core/localization/generated/app_localizations.dart';
import 'package:medireminder/core/theme/app_theme.dart';
import 'package:medireminder/core/notifications/notification_service.dart';
import 'package:medireminder/data/models/dose_entry.dart';
import 'package:medireminder/data/models/food_instruction.dart';
import 'package:medireminder/data/models/medicine.dart';
import 'package:medireminder/data/models/medicine_frequency.dart';
import 'package:medireminder/data/models/medicine_schedule.dart';
import 'package:medireminder/features/caregiver/caregiver_dashboard_screen.dart';
import 'package:medireminder/features/history/adherence_report_screen.dart';
import 'package:medireminder/features/history/doctor_report_screen.dart';
import 'package:medireminder/features/home/dose_alarm_screen.dart';
import 'package:medireminder/features/home/vitals_log_screen.dart';
import 'package:medireminder/features/home/voice_mode_screen.dart';
import 'package:medireminder/features/home/weekly_calendar_screen.dart';
import 'package:medireminder/features/login/login_screen.dart';
import 'package:medireminder/features/medicines/medicine_form_screen.dart';
import 'package:medireminder/features/onboarding/onboarding_screen.dart';
import 'package:medireminder/features/settings/backup_screen.dart';
import 'package:medireminder/features/settings/family_connection_confirm_screen.dart';
import 'package:medireminder/features/settings/family_qr_show_screen.dart';
import 'package:medireminder/features/settings/family_sync_screen.dart';
import 'package:medireminder/features/settings/settings_screen.dart';
import 'package:medireminder/features/splash/splash_screen.dart';
import 'package:medireminder/services/auth_service.dart';
import 'package:medireminder/state/app_state.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../test/test_helpers.dart';

const _label = String.fromEnvironment('SHOT_LABEL', defaultValue: 'current');
const _dark = bool.fromEnvironment('SHOT_DARK');

/// Optional comma-separated list of screen-name prefixes to capture,
/// e.g. `--dart-define=SHOT_ONLY=05,07,13`.
const _only = String.fromEnvironment('SHOT_ONLY');

/// Phone viewport (logical px) — a typical 6.4" Android phone.
const _phone = Size(412, 892);
const _dpr = 2.0;

final _outDir = Directory('screenshots/$_label');
final _boundaryKey = GlobalKey();

Future<void> _loadFonts() async {
  const dir = 'C:/flutter/bin/cache/artifacts/material_fonts';
  final roboto = FontLoader('Roboto');
  for (final w in [
    'thin',
    'light',
    'regular',
    'medium',
    'bold',
    'black',
    'italic',
  ]) {
    final f = File('$dir/roboto-$w.ttf');
    if (f.existsSync()) {
      roboto.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
  }
  await roboto.load();
  final icons = FontLoader('MaterialIcons')
    ..addFont(
      Future.value(
        ByteData.sublistView(
          File('$dir/materialicons-regular.otf').readAsBytesSync(),
        ),
      ),
    );
  await icons.load();
  final mono = FontLoader('monospace')
    ..addFont(
      Future.value(
        ByteData.sublistView(File('C:/Windows/Fonts/consola.ttf').readAsBytesSync()),
      ),
    );
  await mono.load();
}

void _mockPlatformChannels() {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final docs = Directory.systemTemp.createTempSync('shots_docs');
  messenger.setMockMethodCallHandler(
    const MethodChannel('plugins.flutter.io/path_provider'),
    (call) async => docs.path,
  );
  // TTS, notifications etc. — answer everything with null so nothing throws.
  // Permissions report "granted" so screens show their normal state.
  const granted = {
    'areNotificationsEnabled',
    'canScheduleExactNotifications',
    'isIgnoringBatteryOptimizations',
  };
  for (final name in [
    'dexterous.com/flutter/local_notifications',
    'com.family.medireminder/power',
  ]) {
    messenger.setMockMethodCallHandler(
      MethodChannel(name),
      (call) async => granted.contains(call.method) ? true : null,
    );
  }
  for (final name in [
    'flutter_tts',
    'home_widget',
  ]) {
    messenger.setMockMethodCallHandler(
      MethodChannel(name),
      (call) async => null,
    );
  }
}

/// Reports every permission as granted so screens show their normal state
/// (the real plugin is not registered under `flutter test`).
class _GrantedNotifications extends NotificationService {
  @override
  Future<bool> areNotificationsEnabled() async => true;
  @override
  Future<bool> canScheduleExact() async => true;
  @override
  Future<bool> isIgnoringBatteryOptimizations() async => true;
}

/// Rebuilds [env.appState] on top of [_GrantedNotifications].
void _grantPermissions(TestEnv env) {
  env.notifications = _GrantedNotifications();
  env.appState = AppState(
    medicineRepository: env.medicineRepository,
    doseRepository: env.doseRepository,
    settings: env.settings,
    notifications: env.notifications,
    doseScheduler: env.doseScheduler,
    actionHandler: env.actionHandler,
    voice: env.voice,
    sync: env.sync,
  );
}

DateTime _round5(DateTime t) {
  final m = (t.minute / 5).round() * 5;
  return DateTime(t.year, t.month, t.day, t.hour).add(Duration(minutes: m));
}

/// A believable patient: six medicines, a week of history and today's doses
/// spread around "now" so every status is visible.
Future<void> _seed(TestEnv env, {bool empty = false}) async {
  await env.settings.setUserName('Ramesh');
  await env.settings.setUserAge(68);
  await env.settings.setOnboardingDone(true);
  if (_dark) await env.settings.setThemeMode('dark');
  if (empty) {
    await env.appState.init();
    return;
  }

  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  // Clamp relative times into today so the seed works at any hour.
  DateTime rel(int minutes) {
    var t = _round5(now.add(Duration(minutes: minutes)));
    if (!t.isAfter(today)) t = today.add(const Duration(minutes: 5));
    final last = today.add(const Duration(hours: 23, minutes: 55));
    if (t.isAfter(last)) t = last;
    return t;
  }

  final tThyroxine = rel(-180);
  final tMetformin = rel(-95);
  final tAmlodipine = rel(-50);
  final tVitD = rel(40);
  final tCalcium = rel(230);
  const nightStatin = (21, 30);

  MedicineSchedule at(DateTime t) =>
      MedicineSchedule(medicineId: 0, hour: t.hour, minute: t.minute);

  Medicine med(
    String name,
    String dose,
    String unit,
    List<MedicineSchedule> times, {
    FoodInstruction food = FoodInstruction.none,
    bool active = true,
    String notes = '',
    int? stock,
    int? refillAt,
  }) {
    final created = now.subtract(const Duration(days: 30));
    return Medicine(
      name: name,
      dosage: dose,
      dosageUnit: unit,
      notes: notes,
      foodInstruction: food,
      frequency: MedicineFrequency.daily,
      active: active,
      stockCount: stock,
      refillAt: refillAt,
      createdAt: created,
      updatedAt: created,
      schedules: times,
    );
  }

  final meds = <Medicine>[
    med(
      'Thyroxine',
      '50',
      'mcg',
      [at(tThyroxine)],
      food: FoodInstruction.before,
      notes: 'Empty stomach, 30 min before breakfast',
      stock: 48,
      refillAt: 10,
    ),
    med('Metformin', '500', 'mg', [
      at(tMetformin),
      const MedicineSchedule(
        medicineId: 0,
        hour: 20,
        minute: 0,
      ),
    ], food: FoodInstruction.after, stock: 8, refillAt: 10),
    med('Amlodipine', '5', 'mg', [at(tAmlodipine)]),
    med(
      'Vitamin D3',
      '1',
      'capsule',
      [at(tVitD)],
      food: FoodInstruction.withFood,
    ),
    med('Calcium', '1', 'tablet', [at(tCalcium)], food: FoodInstruction.after),
    med(
      'Atorvastatin',
      '10',
      'mg',
      [
        MedicineSchedule(
          medicineId: 0,
          hour: nightStatin.$1,
          minute: nightStatin.$2,
        ),
      ],
      food: FoodInstruction.after,
    ),
    med(
      'Aspirin',
      '75',
      'mg',
      [const MedicineSchedule(medicineId: 0, hour: 14, minute: 0)],
      active: false,
    ),
  ];
  final ids = <String, int>{};
  for (final m in meds) {
    ids[m.name] = await env.medicineRepository.insert(m);
  }

  // Past six days of history: mostly taken, a couple missed / skipped.
  for (var d = 6; d >= 1; d--) {
    final day = today.subtract(Duration(days: d));
    for (final m in meds.where((m) => m.active)) {
      for (final s in m.schedules) {
        final when = DateTime(day.year, day.month, day.day, s.hour, s.minute);
        final dose = await env.doseRepository.ensureDose(
          medicineId: ids[m.name]!,
          scheduledAt: when,
        );
        if (dose == null) continue;
        final roll = (d * 7 + m.name.length + s.hour) % 13;
        if (roll == 0 || roll == 5) {
          await env.doseRepository.markMissed(dose.id!);
        } else if (roll == 9) {
          await env.doseRepository.markSkipped(dose.id!, when);
        } else {
          await env.doseRepository.markTaken(
            dose.id!,
            when.add(Duration(minutes: 2 + roll)),
          );
        }
      }
    }
  }

  // Generates today's (and the coming week's) doses.
  await env.appState.init();

  final todays = await env.doseRepository.getEntriesBetween(
    today,
    today.add(const Duration(days: 1)),
  );
  DoseEntry? find(String name, DateTime t) {
    for (final e in todays) {
      if (e.medicine.name == name && e.dose.scheduledAt == t) return e;
    }
    return null;
  }

  final thy = find('Thyroxine', tThyroxine);
  if (thy != null && tThyroxine.isBefore(now)) {
    await env.doseRepository.markTaken(
      thy.dose.id!,
      tThyroxine.add(const Duration(minutes: 4)),
    );
  }
  final met = find('Metformin', tMetformin);
  if (met != null && tMetformin.isBefore(now)) {
    await env.doseRepository.markTaken(
      met.dose.id!,
      tMetformin.add(const Duration(minutes: 11)),
    );
  }
  // Amlodipine is left pending → it becomes "missed" after the grace period.
  await env.appState.refresh();

  // Vitals readings for the Vitals screen.
  final prefs = await SharedPreferences.getInstance();
  final bp = [
    (128, 84),
    (134, 88),
    (126, 82),
    (131, 85),
    (122, 80),
    (138, 90),
    (124, 81),
  ];
  for (var i = 0; i < bp.length; i++) {
    final t = now.subtract(Duration(days: i, hours: 2));
    final id = 1000 + i;
    await prefs.setStringList('vital_$id', [
      '$id',
      'bloodPressure',
      '${bp[i].$1}',
      '${bp[i].$2}',
      t.toIso8601String(),
      i == 0 ? 'After morning walk' : '',
    ]);
  }
}

Widget _app(TestEnv env, AuthService auth, Widget home) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: env.settings),
      ChangeNotifierProvider.value(value: env.appState),
      ChangeNotifierProvider.value(value: env.sync),
      ChangeNotifierProvider.value(value: auth),
    ],
    child: RepaintBoundary(
      key: _boundaryKey,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: _dark ? ThemeMode.dark : ThemeMode.light,
        home: home,
      ),
    ),
  );
}

void _setView(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = _dpr;
  tester.view.physicalSize = size * _dpr;
  // Status bar + gesture-nav insets, like a real phone.
  tester.view.padding = const FakeViewPadding(top: 28 * _dpr, bottom: 12 * _dpr);
  tester.view.viewPadding = const FakeViewPadding(
    top: 28 * _dpr,
    bottom: 12 * _dpr,
  );
}

Future<void> _settle(WidgetTester tester, {int frames = 14}) async {
  await tester.runAsync(() async {
    for (var i = 0; i < frames; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 40));
      await tester.pump(const Duration(milliseconds: 100));
    }
  });
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _capture(WidgetTester tester, String name) async {
  final boundary =
      _boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: _dpr);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    _outDir.createSync(recursive: true);
    File('${_outDir.path}/$name.png').writeAsBytesSync(
      bytes!.buffer.asUint8List(),
    );
    image.dispose();
  });
}

/// Largest vertical scroll extent on screen (0 when nothing scrolls).
double _scrollExtent(WidgetTester tester) {
  var best = 0.0;
  for (final s in tester.stateList<ScrollableState>(find.byType(Scrollable))) {
    final p = s.position;
    if (p.axis == Axis.vertical &&
        p.hasContentDimensions &&
        p.maxScrollExtent > best) {
      best = p.maxScrollExtent;
    }
  }
  return best;
}

typedef _Setup = Future<void> Function(WidgetTester tester, TestEnv env);

void _shot(
  String name,
  Widget Function(TestEnv env) build, {
  bool empty = false,
  bool full = true,
  _Setup? after,
  int frames = 14,
}) {
  final only = _only.split(',').where((p) => p.trim().isNotEmpty);
  if (only.isNotEmpty && !only.any((p) => name.startsWith(p.trim()))) return;
  testWidgets(name, (tester) async {
    // Tests draw shadows as solid outlines by default; render real ones.
    debugDisableShadows = false;
    _setView(tester, _phone);
    addTearDown(tester.view.reset);
    late TestEnv env;
    late AuthService auth;
    await tester.runAsync(() async {
      env = await TestEnv.create();
      _grantPermissions(env);
      await _seed(env, empty: empty);
      auth = AuthService();
    });
    await tester.runAsync(() async {
      await tester.pumpWidget(_app(env, auth, build(env)));
    });
    await _settle(tester, frames: frames);
    if (after != null) {
      await after(tester, env);
      await _settle(tester, frames: 6);
    }
    await _capture(tester, name);

    if (full) {
      // Lazy lists under-estimate their extent, so grow until nothing scrolls.
      var height = _phone.height;
      var extent = _scrollExtent(tester);
      final grew = extent > 8;
      for (var i = 0; i < 6 && extent > 1; i++) {
        height += extent;
        _setView(tester, Size(_phone.width, height));
        await _settle(tester, frames: 4);
        extent = _scrollExtent(tester);
      }
      if (grew) await _capture(tester, '${name}_full');
    }
    // Unmount so screen timers / animations are disposed before teardown.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    debugDisableShadows = true;
  });
}

/// Switches the real [MainShell] to the tab whose nav label is [label].
_Setup _tab(String label) => (tester, _) async {
  final f = find.descendant(
    of: find.byType(MainShell),
    matching: find.text(label),
  );
  await tester.tap(f.last);
};

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadFonts();
  });
  // Mock handlers are cleared between tests, so install them for each one.
  setUp(_mockPlatformChannels);

  _shot('01_splash', (_) => const SplashScreen(), full: false, frames: 10);
  _shot(
    '02_login',
    (_) => LoginScreen(onSkip: () {}, onSignedIn: () {}),
    full: false,
  );
  _shot('03_onboarding_welcome', (_) => const OnboardingScreen());
  _shot(
    '04_onboarding_permissions',
    (_) => const OnboardingScreen(),
    after: (tester, _) async {
      await tester.tap(find.byType(FilledButton).first);
    },
  );
  _shot('05_home', (_) => const MainShell());
  _shot('06_home_empty', (_) => const MainShell(), empty: true);
  _shot('07_dose_alarm', (env) {
    final next = env.appState.nextDose!;
    return DoseAlarmScreen(entry: next);
  }, full: false);
  _shot('08_medicines', (_) => const MainShell(), after: _tab('Meds'));
  _shot('09_medicine_form_add', (_) => const MedicineFormScreen());
  _shot(
    '10_medicine_form_edit',
    (env) => MedicineFormScreen(
      medicine: env.appState.medicines.firstWhere((m) => m.name == 'Metformin'),
    ),
  );
  _shot('11_history', (_) => const MainShell(), after: _tab('History'));
  _shot('12_profile', (_) => const MainShell(), after: _tab('Profile'));
  _shot('13_settings', (_) => const SettingsScreen());
  _shot('14_weekly_calendar', (_) => const WeeklyCalendarScreen());
  _shot('15_adherence_report', (_) => const AdherenceReportScreen());
  _shot('16_doctor_report', (_) => const DoctorReportScreen());
  _shot('17_voice_mode', (_) => const VoiceModeScreen());
  _shot('18_vitals_log', (_) => const VitalsLogScreen());
  _shot('19_backup', (_) => const BackupScreen());
  _shot('20_family_sync', (_) => const FamilySyncScreen());
  _shot('21_family_qr_show', (_) => const FamilyQrShowScreen(), full: false);
  _shot(
    '22_family_connect_confirm',
    (_) => const FamilyConnectionConfirmScreen(
      familyName: 'Sunita Sharma',
      householdCode: 'ABC123',
      token: 'demo-token',
    ),
  );
  _shot('23_caregiver_dashboard', (env) {
    return const CaregiverDashboardScreen();
  });
  _shot(
    '24_skip_dialog',
    (_) => const MainShell(),
    full: false,
    after: (tester, env) async {
      final skip = find.text('Skip');
      if (skip.evaluate().isNotEmpty) await tester.tap(skip.first);
    },
  );
}
