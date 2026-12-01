import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

class UpdateInfo {
  const UpdateInfo({required this.version, required this.downloadUrl, this.notes = const []});
  final String version;
  final String downloadUrl;
  final List<String> notes;
}

/// Lightweight startup check against the website's version.json for sideloaded APKs.
class UpdateService {
  static const _defaultUrl = 'https://harshilbabariya.github.io/housequest/version.json';
  static const _envUrl = String.fromEnvironment('UPDATE_URL');

  static String get _versionUrl => _envUrl.isNotEmpty ? _envUrl : _defaultUrl;

  static List<int> _parseSemver(String v) =>
      v.split('+').first.split('.').map((p) => int.tryParse(p.trim()) ?? 0).toList();

  static bool isNewer(String remote, String current) {
    final r = _parseSemver(remote);
    final c = _parseSemver(current);
    final len = r.length > c.length ? r.length : c.length;
    for (var i = 0; i < len; i++) {
      final rv = i < r.length ? r[i] : 0;
      final cv = i < c.length ? c[i] : 0;
      if (rv != cv) return rv > cv;
    }
    return false;
  }

  static Future<UpdateInfo?> check(String currentVersion) async {
    if (kIsWeb || !(Platform.isAndroid || Platform.isIOS)) return null;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    try {
      final req = await client.getUrl(Uri.parse(_versionUrl)).timeout(const Duration(seconds: 4));
      final res = await req.close().timeout(const Duration(seconds: 4));
      if (res.statusCode != 200) return null;
      final body = await res.transform(utf8.decoder).join().timeout(const Duration(seconds: 4));
      final data = jsonDecode(body);
      if (data is! Map) return null;
      final remote = (data['version'] as String?)?.trim() ?? '';
      final url = (data['downloadUrl'] as String?)?.trim() ?? '';
      if (remote.isEmpty || url.isEmpty || !isNewer(remote, currentVersion)) return null;
      final notes = ((data['notes'] as List?) ?? const []).map((e) => '$e').toList();
      return UpdateInfo(version: remote, downloadUrl: url, notes: notes);
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
