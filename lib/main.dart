import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'firebase_options.dart';
import 'models/prefs.dart';
import 'models/reporting_preferences.dart';
import 'services/demo_sensors.dart';
import 'services/review_service.dart';
import 'theme/app_theme.dart';
import 'views/compass/compass_screen.dart';
import 'views/flashlight/concert_mode_screen.dart';
import 'views/home_screen.dart';
import 'views/sensors/sensor_check_screen.dart';
import 'views/tools/location_screen.dart';
import 'views/tools/tuner_screen.dart';
import 'views/tools/spirit_level_screen.dart';
import 'views/tools/metal_detector_screen.dart';
import 'views/tools/decibel_meter_screen.dart';
import 'views/tools/altitude_calculator_screen.dart';
import 'views/tools/vibration_analyzer_screen.dart';
import 'views/tools/accelerometer_screen.dart';
import 'viewmodels/sensor_viewmodel.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Reports are optional, so the app opens before they start.
  final firebase = WidgetsBinding.instance.waitUntilFirstFrameRasterized.then(
    (_) =>
        Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform),
  );
  final reportingPrefs = await SharedPreferences.getInstance();
  var previouslyEnabled =
      reportingPrefs.getBool('optional_app_reports') ?? false;
  final reporting = ReportingPreferences(
    reportingPrefs,
    apply: (enabled) async {
      await firebase;
      final analytics = FirebaseAnalytics.instance;
      // Native defaults also keep collection off before Dart can read consent.
      await analytics.setConsent(
        analyticsStorageConsentGranted: enabled,
        adStorageConsentGranted: false,
        adUserDataConsentGranted: false,
        adPersonalizationSignalsConsentGranted: false,
      );
      await analytics.setAnalyticsCollectionEnabled(enabled);
      if (enabled && !previouslyEnabled) {
        // Do not upload crashes cached before this choice was given.
        await FirebaseCrashlytics.instance.deleteUnsentReports();
      }
      await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(
        enabled,
      );
      if (!enabled) {
        await analytics.resetAnalyticsData();
        await FirebaseCrashlytics.instance.deleteUnsentReports();
      }
      previouslyEnabled = enabled;
    },
  );
  final reportsReady = reporting
      .initialize()
      .catchError((_) {
        if (kDebugMode) debugPrint('Could not apply the reporting choice');
      })
      .then((_) => firebase);
  // Without Firebase there is nothing to send.
  void report(VoidCallback send) =>
      reportsReady.then((_) => send(), onError: (_) {});

  FlutterError.onError = (errorDetails) {
    // This handler replaces Flutter's default, which prints errors.
    if (kDebugMode) FlutterError.presentError(errorDetails);
    if (reporting.enabled && !isDeviceLimit(errorDetails.exception)) {
      report(
        () =>
            FirebaseCrashlytics.instance.recordFlutterFatalError(errorDetails),
      );
    }
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    // Returning true below hides the error, so print it in debug builds.
    if (kDebugMode) debugPrint('Uncaught async error: $error\n$stack');
    if (reporting.enabled && !isDeviceLimit(error)) {
      report(
        () =>
            FirebaseCrashlytics.instance.recordError(error, stack, fatal: true),
      );
    }
    return true;
  };

  await Prefs().init();
  unawaited(ReviewService.recordSession());

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  if (kDebugMode && const bool.fromEnvironment('DEMO')) startDemoSensors();

  runApp(
    ChangeNotifierProvider.value(
      value: reporting,
      child: AniniToolsApp(screenNames: _ScreenNames(report)),
    ),
  );
}

/// Holds the screen names back until reports have started.
class _ScreenNames extends NavigatorObserver {
  _ScreenNames(this._report);

  final void Function(VoidCallback send) _report;
  late final _names = FirebaseAnalyticsObserver(
    analytics: FirebaseAnalytics.instance,
  );

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _report(() => _names.didPush(route, previousRoute));

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _report(() => _names.didPop(route, previousRoute));

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _report(() => _names.didReplace(newRoute: newRoute, oldRoute: oldRoute));
}

class AniniToolsApp extends StatelessWidget {
  final NavigatorObserver screenNames;

  const AniniToolsApp({super.key, required this.screenNames});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AniniTools',
      debugShowCheckedModeBanner: false,
      theme: appTheme(),
      navigatorObservers: [screenNames, pageRoutes],
      // Light status bar icons on every screen, as no screen has an AppBar.
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
          systemNavigationBarColor: AppColors.background,
        ),
        child: child!,
      ),
      home: const HomeScreen(),
      // The paths also name the screens in the optional reports. Keep them.
      routes: {
        '/compass': (_) => const CompassScreen(),
        '/concert-mode': (_) => const ConcertModeScreen(),
        '/spirit-level': (_) =>
            _withSensors(const SpiritLevelScreen(), {'orientation'}),
        '/metal-detector': (_) =>
            _withSensors(const MetalDetectorScreen(), {'magnetic'}),
        '/decibel-meter': (_) =>
            _withSensors(const DecibelMeterScreen(), {'sound'}),
        '/altitude-calculator': (_) =>
            _withSensors(const AltitudeCalculatorScreen(), {'pressure', 'gps'}),
        '/vibration-analyzer': (_) => _withSensors(
          const VibrationAnalyzerScreen(),
          {'linearAcceleration'},
        ),
        '/g-force-meter': (_) => _withSensors(const AccelerometerScreen(), {
          'linearAcceleration',
          'gps',
        }),
        '/my-location': (_) => _withSensors(const LocationScreen(), {'gps'}),
        '/tuner': (_) => ChangeNotifierProvider(
          // Faster than the default, so the needle follows the string.
          create: (_) =>
              SensorViewModel(updateEvery: const Duration(milliseconds: 50))
                ..initialize(sensors: {'sound'}),
          child: const TunerScreen(),
        ),
        '/sensor-check': (_) => ChangeNotifierProvider(
          create: (_) => SensorViewModel()..resume(),
          child: const SensorCheckScreen(),
        ),
      },
    );
  }

  /// `create:`, not `.value`, so the view model is disposed when the route pops.
  /// The sensors a screen below still listens to keep running.
  static Widget _withSensors(Widget child, Set<String> sensors) =>
      ChangeNotifierProvider(
        create: (_) => SensorViewModel()..initialize(sensors: sensors),
        child: child,
      );
}
