import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:ispect/ispect.dart';
import 'package:path_provider/path_provider.dart';

enum DemoEnvironment { development, staging, production }

/// The switches of the demo checkout that the Tools screen can change.
final class DemoSettings extends ChangeNotifier {
  static const _initialCartItems = 2;

  bool _paymentFails = true;
  bool _reportFails = false;
  DemoEnvironment _environment = DemoEnvironment.staging;
  int _discountPercent = 0;
  int _cartItems = _initialCartItems;

  bool get paymentFails => _paymentFails;
  set paymentFails(bool value) => _change(() => _paymentFails = value);

  bool get reportFails => _reportFails;
  set reportFails(bool value) => _change(() => _reportFails = value);

  DemoEnvironment get environment => _environment;
  set environment(DemoEnvironment value) => _change(() => _environment = value);

  int get discountPercent => _discountPercent;
  set discountPercent(int value) => _change(() => _discountPercent = value);

  int get cartItems => _cartItems;
  set cartItems(int value) => _change(() => _cartItems = value);

  void refillCart() => cartItems = _initialCartItems;

  void _change(VoidCallback apply) {
    apply();
    notifyListeners();
  }

  late final List<ISpectControl> controls = [
    ISpectToggleControl(
      id: 'payment-fails',
      label: 'Payment fails',
      description: 'The demo checkout gets a 500 from the server',
      read: () => paymentFails,
      write: (value) => paymentFails = value,
    ),
    ISpectToggleControl(
      id: 'report-fails',
      label: 'Report sending fails',
      description: 'The demo tracker does not accept bug reports',
      read: () => reportFails,
      write: (value) => reportFails = value,
    ),
    ISpectChoiceControl<DemoEnvironment>(
      id: 'environment',
      label: 'Environment',
      choices: DemoEnvironment.values,
      read: () => environment,
      write: (value) => environment = value,
    ),
    ISpectNumberControl(
      id: 'discount',
      label: 'Discount',
      unit: '%',
      min: 0,
      max: 50,
      step: 5,
      read: () => discountPercent,
      write: (value) => discountPercent = value.toInt(),
    ),
    ISpectActionControl(
      id: 'refill-cart',
      label: 'Refill the cart',
      run: refillCart,
    ),
  ];

  ISpectMetadata get metadata => ISpectMetadata(
        appName: 'ISpect Example',
        environment: environment.name,
        os: defaultTargetPlatform.name,
        osVersion: kIsWeb ? null : Platform.operatingSystemVersion,
        extra: {'paymentFails': paymentFails},
      );
}

/// Stands in for a tracker such as GitLab or Jira. Nothing leaves the app.
final class DemoTracker {
  DemoTracker(this._settings);

  static const _latency = Duration(seconds: 1);

  final DemoSettings _settings;
  final _issues = <String, String>{};

  Future<String?> send(ISpectReportRequest request) async {
    await Future<void>.delayed(_latency);
    if (_settings.reportFails) {
      throw Exception('The demo tracker is down');
    }
    return _issues.putIfAbsent(
      request.id,
      () => 'https://tracker.example.com/issues/DEMO-${_issues.length + 1}',
    );
  }
}

/// Preferences kept in a JSON file, so that pinned network rules survive a
/// restart. On web they live in memory.
final class DemoPreferences extends ISpectStorage {
  DemoPreferences()
      : super(
          id: 'demo-preferences',
          name: 'Demo preferences',
          allowsChanges: true,
        );

  static const _fileName = 'ispect_demo_preferences.json';

  late final Future<Map<String, Object>> _values = _load();

  @override
  Future<List<String>> keys() async => (await _values).keys.toList();

  @override
  Future<Object?> read(String key) async => (await _values)[key];

  @override
  Future<void> write(String key, Object value) async {
    (await _values)[key] = value;
    await _save();
  }

  @override
  Future<void> delete(String key) async {
    (await _values).remove(key);
    await _save();
  }

  Future<File> _file() async {
    final directory = await getApplicationSupportDirectory();
    return File('${directory.path}/$_fileName');
  }

  Future<Map<String, Object>> _load() async {
    if (!kIsWeb) {
      final file = await _file();
      if (file.existsSync()) {
        final saved = jsonDecode(await file.readAsString());
        return (saved as Map<String, dynamic>).cast<String, Object>();
      }
    }
    return {
      'onboarding_done': true,
      'launch_count': 12,
      'last_search': 'headphones',
      'user_email': 'tester@example.com',
    };
  }

  Future<void> _save() async {
    if (kIsWeb) return;
    final file = await _file();
    await file.parent.create(recursive: true);
    await file.writeAsString(jsonEncode(await _values));
  }
}

/// Shows how a storage with secrets looks: its keys are listed, its values
/// are never read.
final class DemoSecrets extends ISpectStorage {
  DemoSecrets()
      : super(id: 'demo-secrets', name: 'Demo secrets', hidesValues: true);

  final Map<String, Object> _values = {
    'access_token': 'demo-access-token',
    'refresh_token': 'demo-refresh-token',
  };

  @override
  Future<List<String>> keys() async => _values.keys.toList();

  @override
  Future<Object?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, Object value) async => _values[key] = value;

  @override
  Future<void> delete(String key) async => _values.remove(key);
}
