import 'dart:io';

import 'package:flutter/services.dart';

/// Tiny embedded HTTP server serving `assets/cinema3d/` from `127.0.0.1`
/// with full HTTP Range (`206 Partial Content`) support so 1080p MP4 trailers
/// (e.g., Ramayanam's bundled feature clip) stream & seek smoothly on the 3D screen
/// with ZERO external servers or Wi-Fi required!
class LocalCinemaServer {
  LocalCinemaServer._();
  static final LocalCinemaServer instance = LocalCinemaServer._();

  HttpServer? _server;
  String? _baseUrl;
  final Map<String, Uint8List> _videoCache = {};

  Future<String> ensureStarted() async {
    if (_server != null && _baseUrl != null) return _baseUrl!;

    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    _server = server;
    _baseUrl = 'http://127.0.0.1:${server.port}';

    server.listen((HttpRequest req) async {
      try {
        var reqPath = req.uri.path;
        if (reqPath == '/' || reqPath.isEmpty) reqPath = '/index.html';

        final assetKey = 'assets/cinema3d$reqPath';
        final isVideo = reqPath.toLowerCase().endsWith('.mp4') ||
            reqPath.toLowerCase().endsWith('.webm');

        Uint8List bytes;
        if (isVideo && _videoCache.containsKey(assetKey)) {
          bytes = _videoCache[assetKey]!;
        } else {
          final data = await rootBundle.load(assetKey);
          bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
          if (isVideo) _videoCache[assetKey] = bytes;
        }

        final total = bytes.length;
        req.response.headers.set('Access-Control-Allow-Origin', '*');
        req.response.headers.set('Accept-Ranges', 'bytes');
        req.response.headers.contentType = _contentTypeFor(reqPath);

        final rangeHeader = req.headers.value(HttpHeaders.rangeHeader);
        if (rangeHeader != null && rangeHeader.startsWith('bytes=')) {
          final parts = rangeHeader.substring(6).split('-');
          final start = int.tryParse(parts[0]) ?? 0;
          final end = parts.length > 1 && parts[1].isNotEmpty
              ? (int.tryParse(parts[1]) ?? (total - 1))
              : (total - 1);
          final clampedStart = start.clamp(0, total - 1);
          final clampedEnd = end.clamp(clampedStart, total - 1);
          final chunkLength = clampedEnd - clampedStart + 1;

          req.response.statusCode = HttpStatus.partialContent;
          req.response.headers.set('Content-Range', 'bytes $clampedStart-$clampedEnd/$total');
          req.response.headers.set(HttpHeaders.contentLengthHeader, chunkLength);
          req.response.add(Uint8List.sublistView(bytes, clampedStart, clampedEnd + 1));
        } else {
          req.response.headers.set('Cache-Control', 'no-cache');
          req.response.headers.set(HttpHeaders.contentLengthHeader, total);
          req.response.add(bytes);
        }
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
    if (lower.endsWith('.webm')) return ContentType('video', 'webm');
    return ContentType.binary;
  }

  Future<void> stop() async {
    _videoCache.clear();
    await _server?.close(force: true);
    _server = null;
    _baseUrl = null;
  }
}
