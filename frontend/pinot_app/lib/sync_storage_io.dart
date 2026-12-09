import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';

/// Exception thrown when the Python backend returns a 4xx business/validation error.
class PythonApiException implements Exception {
  final String message;
  final int statusCode;

  const PythonApiException(this.message, {this.statusCode = 400});

  @override
  String toString() => message;
}

/// Desktop & Mobile adapter: communicates with the PINOT Python API and holds
/// the active session token in memory.
class PinotPersistenceAdapter {
  static const String _configuredBaseUrl = String.fromEnvironment(
    'PINOT_API_BASE_URL',
    defaultValue: '',
  );

  static String get _host => Platform.isAndroid ? '10.0.2.2' : '127.0.0.1';
  static String get baseUrl {
    final configured = _configuredBaseUrl.trim();
    if (configured.isNotEmpty) {
      return configured.endsWith('/')
          ? configured.substring(0, configured.length - 1)
          : configured;
    }
    return 'http://$_host:8050';
  }

  bool get _isRunningFlutterTest =>
      Platform.environment.containsKey('FLUTTER_TEST');

  File get _cacheFile =>
      File('${Directory.systemTemp.path}/pinot_kelompok2_cache.json');
  String? _sessionToken;

  void setSessionToken(String? token) => _sessionToken = token;

  String _sanitizeAccountKey(String accountKey) {
    final normalized = accountKey.trim().toLowerCase();
    final safe = normalized.replaceAll(RegExp(r'[^a-z0-9._-]'), '_');
    return safe.isEmpty ? 'default' : safe;
  }

  File _pendingSyncFile(String accountKey) {
    final home =
        Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'];
    final baseDir = (home != null && home.isNotEmpty)
        ? '$home${Platform.pathSeparator}.pinot'
        : Directory.systemTemp.path;
    final key = _sanitizeAccountKey(accountKey);
    return File('$baseDir${Platform.pathSeparator}pending_sync_$key.json');
  }

  Future<List<Map<String, dynamic>>> loadPendingSyncOps(
    String accountKey,
  ) async {
    if (_isRunningFlutterTest) return const [];
    try {
      final file = _pendingSyncFile(accountKey);
      if (!await file.exists()) return const [];
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> savePendingSyncOps(
    String accountKey,
    List<Map<String, dynamic>> ops,
  ) async {
    if (_isRunningFlutterTest) return;
    try {
      final file = _pendingSyncFile(accountKey);
      if (ops.isEmpty) {
        if (await file.exists()) await file.delete();
        return;
      }
      await file.parent.create(recursive: true);
      await file.writeAsString(jsonEncode(ops), flush: true);
    } catch (_) {}
  }

  Future<void> clearPendingSyncOps(String accountKey) async {
    if (_isRunningFlutterTest) return;
    try {
      final file = _pendingSyncFile(accountKey);
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  File _quickPresetsFile(String accountKey) {
    final home =
        Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'];
    final baseDir = (home != null && home.isNotEmpty)
        ? '$home${Platform.pathSeparator}.pinot'
        : Directory.systemTemp.path;
    final key = _sanitizeAccountKey(accountKey);
    return File('$baseDir${Platform.pathSeparator}quick_presets_$key.json');
  }

  Future<List<Map<String, dynamic>>> loadQuickPresets(
    String accountKey,
  ) async {
    if (_isRunningFlutterTest) return const [];
    try {
      final file = _quickPresetsFile(accountKey);
      if (!await file.exists()) return const [];
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveQuickPresets(
    String accountKey,
    List<Map<String, dynamic>> presets,
  ) async {
    if (_isRunningFlutterTest) return;
    try {
      final file = _quickPresetsFile(accountKey);
      await file.parent.create(recursive: true);
      await file.writeAsString(jsonEncode(presets), flush: true);
    } catch (_) {}
  }

  Future<void> clearQuickPresets(String accountKey) async {
    if (_isRunningFlutterTest) return;
    try {
      final file = _quickPresetsFile(accountKey);
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  Future<void> clearSnapshot() async {
    try {
      if (await _cacheFile.exists()) await _cacheFile.delete();
    } catch (_) {}
  }

  Future<Map<String, dynamic>?> _sendJsonRequest(
    String targetBaseUrl,
    String method,
    String path, {
    Map<String, dynamic>? body,
    Duration timeout = const Duration(seconds: 2),
  }) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(milliseconds: 1500);
    try {
      final uri = Uri.parse('$targetBaseUrl$path');
      final req = await client.openUrl(method, uri);
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      if (_sessionToken != null) {
        req.headers.set(
          HttpHeaders.authorizationHeader,
          'Bearer $_sessionToken',
        );
      }
      if (body != null) {
        final encodedBody = utf8.encode(jsonEncode(body));
        req.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
        req.contentLength = encodedBody.length;
        req.add(encodedBody);
      }
      final res = await req.close().timeout(timeout);
      final rawText = await res.transform(utf8.decoder).join();
      final decoded = rawText.isNotEmpty
          ? jsonDecode(rawText) as Map<String, dynamic>
          : <String, dynamic>{};

      if (res.statusCode >= 400 && res.statusCode < 500) {
        throw PythonApiException(
          (decoded['error'] ?? decoded['message'] ?? 'Invalid request')
              .toString(),
          statusCode: res.statusCode,
        );
      }
      if (res.statusCode >= 200 && res.statusCode < 300) {
        return decoded;
      }
      return null;
    } on PythonApiException {
      rethrow;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  Future<Map<String, dynamic>?> requestPythonJson(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Duration timeout = const Duration(seconds: 2),
  }) async {
    if (_isRunningFlutterTest) return null;
    final primaryResult = await _sendJsonRequest(
      baseUrl,
      method,
      path,
      body: body,
      timeout: timeout,
    );
    if (primaryResult != null) {
      return primaryResult;
    }
    return null;
  }

  Future<String?> requestPythonText(String path) async {
    if (_isRunningFlutterTest) return null;
    final client = HttpClient()
      ..connectionTimeout = const Duration(milliseconds: 1200);
    try {
      final uri = Uri.parse('$baseUrl$path');
      final req = await client.getUrl(uri);
      if (_sessionToken != null) {
        req.headers.set(
          HttpHeaders.authorizationHeader,
          'Bearer $_sessionToken',
        );
      }
      final res = await req.close().timeout(const Duration(seconds: 2));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        return await res.transform(utf8.decoder).join();
      }
      return null;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  Future<Uint8List?> requestPythonBytes(String path) async {
    if (_isRunningFlutterTest) return null;
    final client = HttpClient()
      ..connectionTimeout = const Duration(milliseconds: 1500);
    try {
      final uri = Uri.parse('$baseUrl$path');
      final req = await client.getUrl(uri);
      if (_sessionToken != null) {
        req.headers.set(
          HttpHeaders.authorizationHeader,
          'Bearer $_sessionToken',
        );
      }
      final res = await req.close().timeout(const Duration(seconds: 5));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final builder = BytesBuilder(copy: false);
        await for (final chunk in res) {
          builder.add(chunk);
        }
        return builder.takeBytes();
      }
      return null;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  Future<String?> saveExportFile({
    required String filename,
    required Uint8List bytes,
    required String mimeType,
  }) async {
    if (_isRunningFlutterTest) return filename;
    try {
      final home =
          Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'];
      Directory targetDir;
      if (home != null && home.isNotEmpty) {
        final downloads = Directory('$home${Platform.pathSeparator}Downloads');
        targetDir = await downloads.exists()
            ? downloads
            : Directory.systemTemp;
      } else {
        targetDir = Directory.systemTemp;
      }
      final outPath = '${targetDir.path}${Platform.pathSeparator}$filename';
      final file = File(outPath);
      await file.writeAsBytes(bytes, flush: true);
      return outPath;
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, String>?> pickReceiptFile() async {
    if (_isRunningFlutterTest) return null;
    try {
      String? selectedPath;
      if (Platform.isMacOS) {
        final proc = await Process.run('osascript', [
          '-e',
          'POSIX path of (choose file with prompt "Pilih Screenshot QRIS / Bukti Transfer" of type {"public.image", "com.adobe.pdf"})',
        ]);
        if (proc.exitCode == 0) {
          selectedPath = proc.stdout.toString().trim();
        }
      } else if (Platform.isLinux) {
        final proc = await Process.run('zenity', [
          '--file-selection',
          '--title=Pilih Bukti Transfer / QRIS',
        ]);
        if (proc.exitCode == 0) {
          selectedPath = proc.stdout.toString().trim();
        }
      } else if (Platform.isWindows) {
        final proc = await Process.run('powershell', [
          '-NoProfile',
          '-Command',
          'Add-Type -AssemblyName System.Windows.Forms; \$f = New-Object System.Windows.Forms.OpenFileDialog; \$f.Filter = "Images & PDF|*.png;*.jpg;*.jpeg;*.webp;*.pdf"; if (\$f.ShowDialog() -eq "OK") { \$f.FileName }',
        ]);
        if (proc.exitCode == 0) {
          selectedPath = proc.stdout.toString().trim();
        }
      }

      if (selectedPath == null || selectedPath.isEmpty) return null;
      final file = File(selectedPath);
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();
      final name = selectedPath.split(Platform.pathSeparator).last;
      return {
        'filename': name,
        'base64': base64Encode(bytes),
      };
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, String>?> captureReceiptCamera() {
    return pickReceiptFile();
  }

  void playFeedbackSound(String kind) {
    if (_isRunningFlutterTest) return;
    try {
      switch (kind) {
        case 'critical':
        case 'celebration':
          HapticFeedback.heavyImpact();
          SystemSound.play(SystemSoundType.alert);
          break;
        case 'warning':
        case 'delete':
          HapticFeedback.mediumImpact();
          SystemSound.play(SystemSoundType.alert);
          break;
        case 'tick':
        case 'tap':
          HapticFeedback.selectionClick();
          break;
        case 'swoosh':
        case 'undo':
        case 'expense':
        case 'pop':
          HapticFeedback.lightImpact();
          SystemSound.play(SystemSoundType.click);
          break;
        default:
          HapticFeedback.lightImpact();
          SystemSound.play(SystemSoundType.click);
      }
    } catch (_) {}
  }
}
