import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/env.dart';
import '../core/telemetry/firebase_telemetry.dart';
import '../features/notifications/data/push_messaging.dart';
import 'app.dart';

/// dev / prod 共用的啟動流程；兩個進入點只差在預期的環境。
Future<void> bootstrap({required String expectedEnv}) async {
  WidgetsFlutterBinding.ensureInitialized();
  Env.ensureValid(expectedEnv: expectedEnv);

  await Supabase.initialize(
    url: Env.supabaseUrl,
    publishableKey: Env.supabasePublishableKey,
  );
  await PushSetup.initialize();
  await TelemetrySetup.initialize(firebaseReady: PushSetup.firebaseReady);

  runApp(const ProviderScope(child: AnyBookingApp()));
}
