import 'dart:io';

import 'package:flutter/services.dart';

/// Tiny embedded HTTP server serving `assets/cinema3d/` from `127.0.0.1`
/// so the interactive 3D Blender auditorium works 100% locally on the phone
/// with ZERO USB cables, ZERO Wi-Fi firewalls, and ZERO blank WebView screens!
class LocalCinemaServer {
  LocalCinemaServer._();
  static final LocalCinemaServer instance = LocalCinemaServer._();

  HttpServer? _server;
  String? _baseUrl;

  Future<String> ensureStarted() async {
    if (_server != null && _baseUrl != null) return _baseUrl!;

    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server = server;
    _baseUrl = 'http://127.0.0.1:${server.port}';

    server.listen((HttpRequest req) async {
      try {
        var reqPath = req.uri.path;
        if (reqPath == '/' || reqPath.isEmpty) reqPath = '/index.html';

        // Strip leading slash to match Flutter asset key
        final assetKey = 'assets/cinema3d$reqPath';
        final data = await rootBundle.load(assetKey);
        final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);

        req.response.headers.set('Access-Control-Allow-Origin', '*');
        req.response.headers.set('Cache-Control', 'no-cache');
        req.response.headers.contentType = _contentTypeFor(reqPath);
        req.response.add(bytes);
        await req.response.close();
      } catch (_) {
        req.response.statusCode = HttpStatus.notFound;
        req.response.write('Not found: ${req.uri.path}');
        await req.response.close();
      }
    });

    return _baseUrl!;
  }

  ContentType _contentTypeFor(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.html')) return ContentType.html;
    if (lower.endsWith('.js')) return ContentType('application', 'javascript', charset: 'utf-8');
    if (lower.endsWith('.css')) return ContentType('text', 'css', charset: 'utf-8');
    if (lower.endsWith('.json')) return ContentType.json;
    if (lower.endsWith('.glb')) return ContentType('model', 'gltf-binary');
    if (lower.endsWith('.gltf')) return ContentType('model', 'gltf+json');
    if (lower.endsWith('.png')) return ContentType('image', 'png');
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return ContentType('image', 'jpeg');
    if (lower.endsWith('.svg')) return ContentType('image', 'svg+xml');
    if (lower.endsWith('.mp4')) return ContentType('video', 'mp4');
    return ContentType.binary;
  }

  Future<void> stop() async {
    await _server?.close(force: true);
    _server = null;
    _baseUrl = null;
  }
}
