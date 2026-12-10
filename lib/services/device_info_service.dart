import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';

abstract class DeviceInfoService {
  /// e.g. "Google Pixel 8 · Android 15 (SDK 35)"
  Future<String> describe();
}

class PlatformDeviceInfoService implements DeviceInfoService {
  PlatformDeviceInfoService([DeviceInfoPlugin? plugin]) : _plugin = plugin ?? DeviceInfoPlugin();

  final DeviceInfoPlugin _plugin;
  String? _cached;

  @override
  Future<String> describe() async => _cached ??= await _load();

  Future<String> _load() async {
    try {
      if (Platform.isAndroid) {
        final a = await _plugin.androidInfo;
        return '${_title(a.manufacturer)} ${a.model} · Android ${a.version.release} '
            '(SDK ${a.version.sdkInt})';
      }
      if (Platform.isIOS) {
        final i = await _plugin.iosInfo;
        return '${i.utsname.machine} · ${i.systemName} ${i.systemVersion}';
      }
      return '${Platform.operatingSystem} ${Platform.operatingSystemVersion}';
    } catch (_) {
      return Platform.operatingSystem;
    }
  }

  String _title(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}
