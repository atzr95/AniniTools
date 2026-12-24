import 'dart:ui' show AppLifecycleState;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The message of the phone, as Flutter adds the states in between only there.
Future<void> _send(AppLifecycleState state) => TestDefaultBinaryMessengerBinding
    .instance
    .defaultBinaryMessenger
    .handlePlatformMessage(
      SystemChannels.lifecycle.name,
      const StringCodec().encodeMessage('$state'),
      (_) {},
    );

Future<void> leaveApp() async {
  await _send(AppLifecycleState.resumed);
  await _send(AppLifecycleState.paused);
}

Future<void> returnToApp() => _send(AppLifecycleState.resumed);
