import 'package:flutter/material.dart';

import '../core/config/env.dart';

/// App 根元件。路由、主題、語系在 M1.4 加入。
class AnyBookingApp extends StatelessWidget {
  const AnyBookingApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AnyBooking',
      debugShowCheckedModeBanner: !Env.isProd,
      home: const Scaffold(
        body: Center(child: Text('AnyBooking (${Env.appEnv})')),
      ),
    );
  }
}
