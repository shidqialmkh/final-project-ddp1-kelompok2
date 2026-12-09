import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

@JS('window.localStorage.getItem')
external JSString? _jsGetItem(JSString key);

@JS('window.localStorage.setItem')
external void _jsSetItem(JSString key, JSString value);

@JS('window.localStorage.removeItem')
external void _jsRemoveItem(JSString key);

@JS('fetch')
external JSPromise<JSObject> _jsFetch(JSString url, [JSObject? options]);

@JS('document')
external JSObject get _jsDocument;

@JS('navigator')
external JSObject get _jsNavigator;

@JS('window.location.hostname')
external JSString? get _jsHostname;

@JS('FileReader')
extension type _JSFileReader._(JSObject _) implements JSObject {
  external factory _JSFileReader();
}

@JS('Blob')
extension type _JSBlob._(JSObject _) implements JSObject {
  external factory _JSBlob(JSArray<JSAny> parts, [JSObject? options]);
}

@JS('URL.createObjectURL')
external JSString _jsCreateObjectURL(JSObject blob);

@JS('URL.revokeObjectURL')
external void _jsRevokeObjectURL(JSString url);

@JS('AudioContext')
extension type _JSAudioContext._(JSObject _) implements JSObject {
  external factory _JSAudioContext();
}

/// Exception thrown when the Python backend returns a 4xx business/validation error.
class PythonApiException implements Exception {
  final String message;
  final int statusCode;

  const PythonApiException(this.message, {this.statusCode = 400});

  @override
  String toString() => message;
}

/// Browser Web adapter: communicates with the PINOT Python Engine over `fetch`
/// and automatically adapts to LAN/Wi-Fi IP when opened from a phone browser.
class PinotPersistenceAdapter {
  static const String _configuredBaseUrl = String.fromEnvironment(
    'PINOT_API_BASE_URL',
    defaultValue: '',
  );

  static String get baseUrl {
    final configured = _configuredBaseUrl.trim();
    if (configured.isNotEmpty) {
      return configured.endsWith('/')
          ? configured.substring(0, configured.length - 1)
          : configured;
    }
    try {
      final host = _jsHostname?.toDart.trim() ?? '';
      if (host.isNotEmpty) {
        return 'http://$host:8050';
      }
    } catch (_) {}
    return 'http://127.0.0.1:8050';
  }
  static const String _storageKey = 'pinot_kelompok2_cashflow_v1';
  static const String _pendingSyncPrefix = 'pinot_kelompok2_pending_sync_v1_';
  static const String _quickPresetsPrefix = 'pinot_kelompok2_quick_presets_v1_';
  String? _sessionToken;
  JSObject? _fallbackAudioCtx;

  void setSessionToken(String? token) => _sessionToken = token;

  String _pendingSyncKey(String accountKey) {
    final normalized = accountKey.trim().toLowerCase();
    final safe = normalized.replaceAll(RegExp(r'[^a-z0-9._-]'), '_');
    return '$_pendingSyncPrefix${safe.isEmpty ? 'default' : safe}';
  }

  String _quickPresetsKey(String accountKey) {
    final normalized = accountKey.trim().toLowerCase();
    final safe = normalized.replaceAll(RegExp(r'[^a-z0-9._-]'), '_');
    return '$_quickPresetsPrefix${safe.isEmpty ? 'default' : safe}';
  }

  Future<List<Map<String, dynamic>>> loadPendingSyncOps(
    String accountKey,
  ) async {
    try {
      final raw = _jsGetItem(_pendingSyncKey(accountKey).toJS)?.toDart ?? '';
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
    try {
      final key = _pendingSyncKey(accountKey);
      if (ops.isEmpty) {
        _jsRemoveItem(key.toJS);
        return;
      }
      _jsSetItem(key.toJS, jsonEncode(ops).toJS);
    } catch (_) {}
  }

  Future<void> clearPendingSyncOps(String accountKey) async {
    try {
      _jsRemoveItem(_pendingSyncKey(accountKey).toJS);
    } catch (_) {}
  }

  Future<List<Map<String, dynamic>>> loadQuickPresets(
    String accountKey,
  ) async {
    try {
      final raw = _jsGetItem(_quickPresetsKey(accountKey).toJS)?.toDart ?? '';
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
    try {
      _jsSetItem(_quickPresetsKey(accountKey).toJS, jsonEncode(presets).toJS);
    } catch (_) {}
  }

  Future<void> clearQuickPresets(String accountKey) async {
    try {
      _jsRemoveItem(_quickPresetsKey(accountKey).toJS);
    } catch (_) {}
  }

  Future<void> clearSnapshot() async {
    try {
      _jsRemoveItem(_storageKey.toJS);
    } catch (_) {}
  }

  Future<Map<String, dynamic>?> _sendJsonRequest(
    String targetBaseUrl,
    String method,
    String path, {
    Map<String, dynamic>? body,
    Duration timeout = const Duration(seconds: 2),
  }) async {
    try {
      final opts = JSObject();
      opts['method'] = method.toJS;
      final headers = JSObject();
      if (_sessionToken != null) {
        headers['Authorization'] = 'Bearer $_sessionToken'.toJS;
      }
      if (body != null) {
        headers['Content-Type'] = 'application/json'.toJS;
        opts['body'] = jsonEncode(body).toJS;
      }
      opts['headers'] = headers;

      final res = await _jsFetch(
        '$targetBaseUrl$path'.toJS,
        opts,
      ).toDart.timeout(timeout);
      final status = (res['status'] as JSNumber).toDartInt;
      final textPromise = res.callMethod<JSPromise<JSString>>('text'.toJS);
      final rawText = (await textPromise.toDart).toDart;
      final decoded = rawText.isNotEmpty
          ? jsonDecode(rawText) as Map<String, dynamic>
          : <String, dynamic>{};

      if (status >= 400 && status < 500) {
        throw PythonApiException(
          (decoded['error'] ?? decoded['message'] ?? 'Invalid request')
              .toString(),
          statusCode: status,
        );
      }
      if (status >= 200 && status < 300) {
        return decoded;
      }
      return null;
    } on PythonApiException {
      rethrow;
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> requestPythonJson(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Duration timeout = const Duration(seconds: 2),
  }) async {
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
    try {
      final opts = JSObject();
      if (_sessionToken != null) {
        final headers = JSObject();
        headers['Authorization'] = 'Bearer $_sessionToken'.toJS;
        opts['headers'] = headers;
      }
      final res = await _jsFetch(
        '$baseUrl$path'.toJS,
        opts,
      ).toDart.timeout(const Duration(seconds: 2));
      final status = (res['status'] as JSNumber).toDartInt;
      if (status >= 200 && status < 300) {
        final textPromise = res.callMethod<JSPromise<JSString>>('text'.toJS);
        return (await textPromise.toDart).toDart;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<Uint8List?> requestPythonBytes(String path) async {
    try {
      final opts = JSObject();
      if (_sessionToken != null) {
        final headers = JSObject();
        headers['Authorization'] = 'Bearer $_sessionToken'.toJS;
        opts['headers'] = headers;
      }
      final res = await _jsFetch(
        '$baseUrl$path'.toJS,
        opts,
      ).toDart.timeout(const Duration(seconds: 5));
      final status = (res['status'] as JSNumber).toDartInt;
      if (status >= 200 && status < 300) {
        final bufPromise =
            res.callMethod<JSPromise<JSArrayBuffer>>('arrayBuffer'.toJS);
        final arrayBuf = await bufPromise.toDart;
        return arrayBuf.toDart.asUint8List();
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<String?> saveExportFile({
    required String filename,
    required Uint8List bytes,
    required String mimeType,
  }) async {
    try {
      final blobOpts = JSObject()..['type'] = mimeType.toJS;
      final parts = <JSAny>[bytes.toJS].toJS;
      final blob = _JSBlob(parts, blobOpts);
      final url = _jsCreateObjectURL(blob);

      final anchor = _jsDocument.callMethod<JSObject>(
        'createElement'.toJS,
        'a'.toJS,
      );
      anchor['href'] = url;
      anchor['download'] = filename.toJS;
      final body = _jsDocument['body'] as JSObject;
      body.callMethod<JSAny?>('appendChild'.toJS, anchor);
      anchor.callMethod<JSAny?>('click'.toJS);
      anchor.callMethod<JSAny?>('remove'.toJS);
      _jsRevokeObjectURL(url);
      return filename;
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, String>?> pickReceiptFile() async {
    final completer = Completer<Map<String, String>?>();
    try {
      final input = _jsDocument.callMethod<JSObject>(
        'createElement'.toJS,
        'input'.toJS,
      );
      input['type'] = 'file'.toJS;
      input['accept'] = 'image/*,application/pdf,.pdf'.toJS;
      final inputStyle = input['style'] as JSObject;
      inputStyle['position'] = 'fixed'.toJS;
      inputStyle['left'] = '-9999px'.toJS;
      inputStyle['opacity'] = '0'.toJS;
      final body = _jsDocument['body'] as JSObject?;
      body?.callMethod<JSAny?>('appendChild'.toJS, input);

      void cleanupInput() {
        try {
          input.callMethod<JSAny?>('remove'.toJS);
        } catch (_) {}
      }

      input['onchange'] = ((JSAny? _) {
        if (completer.isCompleted) return;
        final files = input['files'] as JSObject?;
        final length = (files?['length'] as JSNumber?)?.toDartInt ?? 0;
        if (files == null || length == 0) {
          cleanupInput();
          completer.complete(null);
          return;
        }
        final file = files.callMethod<JSObject>('item'.toJS, 0.toJS);
        final fileName =
            (file['name'] as JSString?)?.toDart ?? 'receipt_upload.png';

        final reader = _JSFileReader();
        reader['onload'] = ((JSAny? _) {
          cleanupInput();
          if (completer.isCompleted) return;
          final dataUrl = (reader['result'] as JSString?)?.toDart ?? '';
          final b64 = dataUrl.contains(',')
              ? dataUrl.split(',').last
              : dataUrl;
          completer.complete({'filename': fileName, 'base64': b64});
        }).toJS;
        reader['onerror'] = ((JSAny? _) {
          cleanupInput();
          if (!completer.isCompleted) completer.complete(null);
        }).toJS;
        reader.callMethod<JSAny?>('readAsDataURL'.toJS, file);
      }).toJS;

      input['oncancel'] = ((JSAny? _) {
        cleanupInput();
        if (!completer.isCompleted) completer.complete(null);
      }).toJS;

      input.callMethod<JSAny?>('click'.toJS);
      return await completer.future;
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, String>?> _pickMobileCameraInputFallback() async {
    final completer = Completer<Map<String, String>?>();
    try {
      final input = _jsDocument.callMethod<JSObject>(
        'createElement'.toJS,
        'input'.toJS,
      );
      input['type'] = 'file'.toJS;
      input['accept'] = 'image/*'.toJS;
      input['capture'] = 'environment'.toJS;
      final inputStyle = input['style'] as JSObject;
      inputStyle['position'] = 'fixed'.toJS;
      inputStyle['left'] = '-9999px'.toJS;
      inputStyle['opacity'] = '0'.toJS;
      final body = _jsDocument['body'] as JSObject?;
      body?.callMethod<JSAny?>('appendChild'.toJS, input);

      void cleanupInput() {
        try {
          input.callMethod<JSAny?>('remove'.toJS);
        } catch (_) {}
      }

      input['onchange'] = ((JSAny? _) {
        if (completer.isCompleted) return;
        final files = input['files'] as JSObject?;
        final length = (files?['length'] as JSNumber?)?.toDartInt ?? 0;
        if (files == null || length == 0) {
          cleanupInput();
          completer.complete(null);
          return;
        }
        final file = files.callMethod<JSObject>('item'.toJS, 0.toJS);
        final reader = _JSFileReader();
        reader['onload'] = ((JSAny? _) {
          cleanupInput();
          if (completer.isCompleted) return;
          final dataUrl = (reader['result'] as JSString?)?.toDart ?? '';
          final b64 = dataUrl.contains(',')
              ? dataUrl.split(',').last
              : dataUrl;
          completer.complete({
            'filename': 'camera_struk_${DateTime.now().millisecondsSinceEpoch}.png',
            'base64': b64,
          });
        }).toJS;
        reader['onerror'] = ((JSAny? _) {
          cleanupInput();
          if (!completer.isCompleted) completer.complete(null);
        }).toJS;
        reader.callMethod<JSAny?>('readAsDataURL'.toJS, file);
      }).toJS;

      input['oncancel'] = ((JSAny? _) {
        cleanupInput();
        if (!completer.isCompleted) completer.complete(null);
      }).toJS;

      input.callMethod<JSAny?>('click'.toJS);
      return await completer.future;
    } catch (_) {
      return null;
    }
  }

  /// Opens a live webcam / rear-camera viewfinder modal in the browser to snap a physical receipt.
  Future<Map<String, String>?> captureReceiptCamera() async {
    final mediaDevices = _jsNavigator['mediaDevices'] as JSObject?;
    if (mediaDevices == null) {
      return _pickMobileCameraInputFallback();
    }

    JSObject? stream;
    JSObject? overlay;

    void cleanup() {
      try {
        if (stream != null) {
          final tracks = stream.callMethod<JSObject>('getTracks'.toJS);
          final len = (tracks['length'] as JSNumber?)?.toDartInt ?? 0;
          for (var i = 0; i < len; i++) {
            final track = tracks[i.toString()] as JSObject?;
            track?.callMethod<JSAny?>('stop'.toJS);
          }
        }
      } catch (_) {}
      try {
        overlay?.callMethod<JSAny?>('remove'.toJS);
      } catch (_) {}
    }

    try {
      final constraints = JSObject();
      final videoOpts = JSObject();
      final facing = JSObject();
      facing['ideal'] = 'environment'.toJS;
      videoOpts['facingMode'] = facing;
      final idealW = JSObject()..['ideal'] = 1600.toJS;
      videoOpts['width'] = idealW;
      constraints['video'] = videoOpts;
      constraints['audio'] = false.toJS;

      final streamPromise = mediaDevices.callMethod<JSPromise<JSObject>>(
        'getUserMedia'.toJS,
        constraints,
      );
      stream = await streamPromise.toDart;
    } catch (_) {
      cleanup();
      return _pickMobileCameraInputFallback();
    }

    final completer = Completer<Map<String, String>?>();
    try {
      final body = _jsDocument['body'] as JSObject;
      overlay = _jsDocument.callMethod<JSObject>(
        'createElement'.toJS,
        'div'.toJS,
      );
      final overlayStyle = overlay['style'] as JSObject;
      overlayStyle['position'] = 'fixed'.toJS;
      overlayStyle['inset'] = '0'.toJS;
      overlayStyle['zIndex'] = '999999'.toJS;
      overlayStyle['background'] = 'rgba(15, 23, 42, 0.92)'.toJS;
      overlayStyle['display'] = 'flex'.toJS;
      overlayStyle['flexDirection'] = 'column'.toJS;
      overlayStyle['alignItems'] = 'center'.toJS;
      overlayStyle['justifyContent'] = 'center'.toJS;
      overlayStyle['padding'] = '20px'.toJS;
      overlayStyle['fontFamily'] = 'sans-serif'.toJS;

      final titleEl = _jsDocument.callMethod<JSObject>(
        'createElement'.toJS,
        'div'.toJS,
      );
      titleEl['textContent'] =
          'Arahkan Struk Belanja / Bukti Pembayaran ke Kamera'.toJS;
      final titleStyle = titleEl['style'] as JSObject;
      titleStyle['color'] = '#FFFFFF'.toJS;
      titleStyle['fontSize'] = '15px'.toJS;
      titleStyle['fontWeight'] = '700'.toJS;
      titleStyle['marginBottom'] = '12px'.toJS;

      final video = _jsDocument.callMethod<JSObject>(
        'createElement'.toJS,
        'video'.toJS,
      );
      video['autoplay'] = true.toJS;
      video['playsInline'] = true.toJS;
      video['srcObject'] = stream;
      final vStyle = video['style'] as JSObject;
      vStyle['width'] = '100%'.toJS;
      vStyle['maxWidth'] = '460px'.toJS;
      vStyle['maxHeight'] = '62vh'.toJS;
      vStyle['objectFit'] = 'cover'.toJS;
      vStyle['borderRadius'] = '16px'.toJS;
      vStyle['border'] = '2px solid rgba(96, 165, 250, 0.7)'.toJS;
      vStyle['background'] = '#000'.toJS;

      final btnRow = _jsDocument.callMethod<JSObject>(
        'createElement'.toJS,
        'div'.toJS,
      );
      final rStyle = btnRow['style'] as JSObject;
      rStyle['display'] = 'flex'.toJS;
      rStyle['gap'] = '12px'.toJS;
      rStyle['marginTop'] = '16px'.toJS;

      final cancelBtn = _jsDocument.callMethod<JSObject>(
        'createElement'.toJS,
        'button'.toJS,
      );
      cancelBtn['textContent'] = 'Batal'.toJS;
      final cStyle = cancelBtn['style'] as JSObject;
      cStyle['padding'] = '12px 22px'.toJS;
      cStyle['borderRadius'] = '11px'.toJS;
      cStyle['border'] = '1px solid rgba(255,255,255,0.35)'.toJS;
      cStyle['background'] = 'transparent'.toJS;
      cStyle['color'] = '#FFFFFF'.toJS;
      cStyle['fontWeight'] = '700'.toJS;
      cStyle['cursor'] = 'pointer'.toJS;

      final snapBtn = _jsDocument.callMethod<JSObject>(
        'createElement'.toJS,
        'button'.toJS,
      );
      snapBtn['textContent'] = 'Jepret Struk'.toJS;
      final sStyle = snapBtn['style'] as JSObject;
      sStyle['padding'] = '12px 28px'.toJS;
      sStyle['borderRadius'] = '11px'.toJS;
      sStyle['border'] = 'none'.toJS;
      sStyle['background'] = '#2563EB'.toJS;
      sStyle['color'] = '#FFFFFF'.toJS;
      sStyle['fontWeight'] = '700'.toJS;
      sStyle['cursor'] = 'pointer'.toJS;

      cancelBtn['onclick'] = ((JSAny? _) {
        cleanup();
        if (!completer.isCompleted) completer.complete(null);
      }).toJS;

      snapBtn['onclick'] = ((JSAny? _) {
        try {
          final vw = (video['videoWidth'] as JSNumber?)?.toDartInt ?? 1280;
          final vh = (video['videoHeight'] as JSNumber?)?.toDartInt ?? 720;
          final canvas = _jsDocument.callMethod<JSObject>(
            'createElement'.toJS,
            'canvas'.toJS,
          );
          canvas['width'] = (vw > 0 ? vw : 1280).toJS;
          canvas['height'] = (vh > 0 ? vh : 720).toJS;
          final ctx2d = canvas.callMethod<JSObject>(
            'getContext'.toJS,
            '2d'.toJS,
          );
          ctx2d.callMethod<JSAny?>('drawImage'.toJS, video, 0.toJS, 0.toJS);
          final dataUrl = canvas
              .callMethod<JSString>('toDataURL'.toJS, 'image/png'.toJS)
              .toDart;
          final b64 = dataUrl.contains(',')
              ? dataUrl.split(',').last
              : dataUrl;
          cleanup();
          if (!completer.isCompleted) {
            completer.complete({
              'filename':
                  'struk_kamera_${DateTime.now().millisecondsSinceEpoch}.png',
              'base64': b64,
            });
          }
        } catch (_) {
          cleanup();
          if (!completer.isCompleted) completer.complete(null);
        }
      }).toJS;

      btnRow.callMethod<JSAny?>('appendChild'.toJS, cancelBtn);
      btnRow.callMethod<JSAny?>('appendChild'.toJS, snapBtn);
      overlay.callMethod<JSAny?>('appendChild'.toJS, titleEl);
      overlay.callMethod<JSAny?>('appendChild'.toJS, video);
      overlay.callMethod<JSAny?>('appendChild'.toJS, btnRow);
      body.callMethod<JSAny?>('appendChild'.toJS, overlay);

      return await completer.future;
    } catch (_) {
      cleanup();
      return null;
    }
  }

  /// Plays a crisp synthesized sound. Uses the native helper in web/index.html
  /// if present, and falls back to direct Web Audio API from Dart so sounds
  /// still play reliably even if a service worker cached an older index.html.
  void playFeedbackSound(String kind) {
    try {
      if (globalContext.has('__pinotPlaySound')) {
        globalContext.callMethod<JSAny?>('__pinotPlaySound'.toJS, kind.toJS);
        return;
      }
      _playDirectWebAudio(kind);
    } catch (_) {
      try {
        _playDirectWebAudio(kind);
      } catch (_) {}
    }
  }

  void _playDirectWebAudio(String kind) {
    var ctx = _fallbackAudioCtx;
    String? state;
    if (ctx != null) {
      try {
        state = (ctx['state'] as JSString?)?.toDart;
      } catch (_) {}
    }
    if (ctx == null || state == 'closed') {
      ctx = _JSAudioContext();
      _fallbackAudioCtx = ctx;
      try {
        state = (ctx['state'] as JSString?)?.toDart;
      } catch (_) {}
    }

    void run(JSObject activeCtx) {
      try {
        final now = (activeCtx['currentTime'] as JSNumber).toDartDouble;
        final dest = activeCtx['destination'] as JSObject;

        void tone(
          double freq,
          double startOffset,
          double dur,
          double peakGain, {
          String waveType = 'sine',
          double? endFreq,
        }) {
          final osc = activeCtx.callMethod<JSObject>('createOscillator'.toJS);
          final gain = activeCtx.callMethod<JSObject>('createGain'.toJS);
          osc['type'] = waveType.toJS;
          final freqParam = osc['frequency'] as JSObject;
          freqParam.callMethod<JSAny?>(
            'setValueAtTime'.toJS,
            freq.toJS,
            (now + startOffset).toJS,
          );
          if (endFreq != null && endFreq > 0) {
            freqParam.callMethod<JSAny?>(
              'exponentialRampToValueAtTime'.toJS,
              endFreq.toJS,
              (now + startOffset + dur).toJS,
            );
          }
          final gainParam = gain['gain'] as JSObject;
          gainParam.callMethod<JSAny?>(
            'setValueAtTime'.toJS,
            0.0001.toJS,
            (now + startOffset).toJS,
          );
          gainParam.callMethod<JSAny?>(
            'linearRampToValueAtTime'.toJS,
            peakGain.toJS,
            (now + startOffset + 0.012).toJS,
          );
          gainParam.callMethod<JSAny?>(
            'exponentialRampToValueAtTime'.toJS,
            0.0001.toJS,
            (now + startOffset + dur).toJS,
          );
          osc.callMethod<JSAny?>('connect'.toJS, gain);
          gain.callMethod<JSAny?>('connect'.toJS, dest);
          osc.callMethod<JSAny?>('start'.toJS, (now + startOffset).toJS);
          osc.callMethod<JSAny?>(
            'stop'.toJS,
            (now + startOffset + dur + 0.02).toJS,
          );
        }

        switch (kind) {
          case 'tap':
            tone(540.0, 0.0, 0.065, 0.24, waveType: 'triangle', endFreq: 360.0);
            break;
          case 'tick':
            tone(720.0, 0.0, 0.05, 0.18, waveType: 'sine', endFreq: 560.0);
            break;
          case 'swoosh':
            tone(260.0, 0.0, 0.16, 0.24, waveType: 'sine', endFreq: 560.0);
            tone(390.0, 0.03, 0.13, 0.16, waveType: 'triangle', endFreq: 700.0);
            break;
          case 'income':
          case 'coin':
            tone(659.25, 0.0, 0.11, 0.28);
            tone(830.61, 0.075, 0.12, 0.28);
            tone(987.77, 0.15, 0.20, 0.30);
            break;
          case 'expense':
          case 'pop':
            tone(460.0, 0.0, 0.09, 0.28, waveType: 'triangle', endFreq: 640.0);
            tone(640.0, 0.065, 0.11, 0.22);
            break;
          case 'delete':
            tone(440.0, 0.0, 0.12, 0.26, endFreq: 260.0);
            break;
          case 'undo':
            tone(392.0, 0.0, 0.10, 0.24);
            tone(587.33, 0.075, 0.13, 0.26);
            break;
          case 'celebration':
            tone(523.25, 0.0, 0.13, 0.28);
            tone(659.25, 0.09, 0.14, 0.28);
            tone(783.99, 0.18, 0.16, 0.30);
            tone(1046.50, 0.27, 0.30, 0.32);
            break;
          case 'blocked':
            tone(220.0, 0.0, 0.085, 0.32, waveType: 'triangle', endFreq: 145.0);
            tone(175.0, 0.09, 0.11, 0.30, waveType: 'triangle', endFreq: 115.0);
            break;
          case 'error':
          case 'fail':
            tone(310.0, 0.0, 0.11, 0.30, waveType: 'triangle', endFreq: 240.0);
            tone(235.0, 0.11, 0.16, 0.32, waveType: 'triangle', endFreq: 150.0);
            break;
          case 'critical':
            tone(659.25, 0.0, 0.14, 0.32);
            tone(493.88, 0.15, 0.20, 0.32);
            break;
          case 'warning':
            tone(523.25, 0.0, 0.13, 0.28);
            tone(440.0, 0.13, 0.16, 0.26);
            break;
          default:
            tone(587.33, 0.0, 0.11, 0.26);
            tone(880.0, 0.095, 0.18, 0.28);
        }
      } catch (_) {}
    }

    if (state == 'suspended') {
      final activeCtx = ctx;
      try {
        final p = activeCtx.callMethod<JSPromise<JSAny?>>('resume'.toJS);
        p.toDart.then((_) => run(activeCtx)).catchError((_) {});
      } catch (_) {
        run(activeCtx);
      }
    } else {
      run(ctx);
    }
  }
}
