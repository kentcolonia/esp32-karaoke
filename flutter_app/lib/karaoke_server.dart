import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

class Song {
  const Song({
    required this.uid,
    required this.id,
    required this.title,
  });

  final int uid;
  final String id;
  final String title;

  Map<String, Object> toJson() => {
        'uid': uid,
        'id': id,
        'title': title,
      };
}

class KaraokeServer {
  KaraokeServer({
    required this.youtubeApiKey,
    this.port = 8080,
    this.maxSongs = 30,
    this.onQueueChanged,
  });

  String youtubeApiKey;
  final int port;
  final int maxSongs;
  final void Function(List<Song> queue)? onQueueChanged;

  HttpServer? _server;
  String _remoteHtml = '';
  String _tvHtml = '';
  final List<Song> _queue = [];
  int _nextUid = 1;

  bool get isRunning => _server != null;
  List<Song> get queue => List.unmodifiable(_queue);

  static final RegExp _videoIdPattern = RegExp(r'^[A-Za-z0-9_-]{11}$');

  Future<void> start() async {
    if (_server != null) return;
    _remoteHtml = await rootBundle.loadString('assets/remote.html');
    _tvHtml = await rootBundle.loadString('assets/tv.html');

    final server = await HttpServer.bind(InternetAddress.anyIPv4, port);
    _server = server;
    server.listen(_handleRequest);
  }

  Future<void> stop() async {
    final server = _server;
    _server = null;
    await server?.close(force: true);
  }

  void skipOrRemove(int uid) {
    final before = _queue.length;
    _queue.removeWhere((s) => s.uid == uid);
    if (_queue.length != before) {
      onQueueChanged?.call(queue);
    }
  }

  String? addSong(String id, String title) {
    if (!_videoIdPattern.hasMatch(id) || title.length > 400) {
      return 'bad request';
    }
    if (_queue.length >= maxSongs) {
      return 'full';
    }
    _queue.add(Song(uid: _nextUid++, id: id, title: title));
    onQueueChanged?.call(queue);
    return null;
  }

  void clearQueue() {
    if (_queue.isEmpty) return;
    _queue.clear();
    onQueueChanged?.call(queue);
  }

  Future<void> _handleRequest(HttpRequest req) async {
    final res = req.response;
    try {
      final path = req.uri.path;
      switch (path) {
        case '/':
          res.headers.contentType = ContentType.html;
          res.write(_remoteHtml);
        case '/tv':
          res.headers.contentType = ContentType.html;
          res.write(_tvHtml);
        case '/key':
          res.headers.contentType = ContentType.text;
          res.write(youtubeApiKey);
        case '/q':
          res.headers.contentType = ContentType.json;
          res.write(jsonEncode(_queue.map((s) => s.toJson()).toList()));
        case '/add':
          if (req.method != 'POST') {
            res.statusCode = HttpStatus.methodNotAllowed;
            res.write('method not allowed');
            break;
          }
          final id = req.uri.queryParameters['id'] ?? '';
          final title = req.uri.queryParameters['title'] ?? '';
          if (!_videoIdPattern.hasMatch(id) || title.length > 400) {
            res.statusCode = HttpStatus.badRequest;
            res.write('bad request');
            break;
          }
          if (_queue.length >= maxSongs) {
            res.statusCode = HttpStatus.conflict;
            res.write('full');
            break;
          }
          _queue.add(Song(uid: _nextUid++, id: id, title: title));
          onQueueChanged?.call(queue);
          res.headers.contentType = ContentType.text;
          res.write('ok');
        case '/done':
          if (req.method != 'POST') {
            res.statusCode = HttpStatus.methodNotAllowed;
            res.write('method not allowed');
            break;
          }
          final uid = int.tryParse(req.uri.queryParameters['uid'] ?? '');
          if (uid != null) {
            skipOrRemove(uid);
          }
          res.headers.contentType = ContentType.text;
          res.write('ok');
        default:
          res.statusCode = HttpStatus.notFound;
          res.write('not found');
      }
    } catch (e) {
      res.statusCode = HttpStatus.internalServerError;
      res.write('error: $e');
    } finally {
      await res.close();
    }
  }
}
