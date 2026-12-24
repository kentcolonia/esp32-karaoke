import 'dart:io';

import 'package:flutter/material.dart';
import 'package:network_info_plus/network_info_plus.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'karaoke_server.dart';

void main() {
  runApp(const KaraokeHostApp());
}

class KaraokeHostApp extends StatelessWidget {
  const KaraokeHostApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Karaoke Host',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFFFD60A),
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xFF14213D),
        useMaterial3: true,
      ),
      home: const HostHomePage(),
    );
  }
}

class HostHomePage extends StatefulWidget {
  const HostHomePage({super.key});

  @override
  State<HostHomePage> createState() => _HostHomePageState();
}

class _HostHomePageState extends State<HostHomePage> {
  static const String _defaultApiKey = String.fromEnvironment('YOUTUBE_API_KEY');
  final TextEditingController _apiKeyController = TextEditingController(
    text: _defaultApiKey,
  );
  late final KaraokeServer _server;

  String? _localIp;
  String? _statusMessage;
  bool _running = false;
  List<Song> _queue = const [];

  @override
  void initState() {
    super.initState();
    _server = KaraokeServer(
      youtubeApiKey: '',
      port: 8080,
      onQueueChanged: (queue) {
        if (mounted) {
          setState(() => _queue = queue);
        }
      },
    );
  }

  @override
  void dispose() {
    _apiKeyController.dispose();
    _server.stop();
    super.dispose();
  }

  Future<String?> _findLocalIp() async {
    try {
      final wifiIp = await NetworkInfo().getWifiIP();
      if (wifiIp != null && wifiIp.isNotEmpty) return wifiIp;
    } catch (_) {
      // Fall back to scanning network interfaces.
    }

    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          if (!addr.isLoopback) return addr.address;
        }
      }
    } catch (_) {
      // Ignore interface enumeration errors.
    }
    return null;
  }

  Future<void> _toggleServer() async {
    if (_running) {
      await _server.stop();
      setState(() {
        _running = false;
        _statusMessage = 'Server stopped.';
      });
      return;
    }

    final apiKey = _apiKeyController.text.trim();
    _server.youtubeApiKey = apiKey;

    try {
      final ip = await _findLocalIp();
      await _server.start();
      setState(() {
        _localIp = ip;
        _running = true;
        _statusMessage = apiKey.isEmpty
            ? 'Running, but YouTube API key is empty.'
            : 'Server running on port ${_server.port}.';
      });
    } catch (e) {
      setState(() {
        _statusMessage = 'Failed to start server: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final host = _localIp ?? '<phone-ip>';
    final remoteUrl = 'http://$host:${_server.port}';
    final tvUrl = '$remoteUrl/tv';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Karaoke Host'),
        backgroundColor: const Color(0xFF14213D),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _apiKeyController,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'YouTube Data API v3 Key',
              border: OutlineInputBorder(),
              helperText: 'Keep empty only if testing the queue UI.',
            ),
            onChanged: (value) {
              _server.youtubeApiKey = value.trim();
            },
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _toggleServer,
            style: FilledButton.styleFrom(
              backgroundColor: _running ? Colors.redAccent : const Color(0xFFFFD60A),
              foregroundColor: _running ? Colors.white : const Color(0xFF14213D),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            icon: Icon(_running ? Icons.stop : Icons.play_arrow),
            label: Text(_running ? 'Stop Server' : 'Start Karaoke Server'),
          ),
          if (_statusMessage != null) ...[
            const SizedBox(height: 8),
            Text(
              _statusMessage!,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          if (_running) ...[
            const SizedBox(height: 20),
            _UrlQrCard(
              title: 'Phones (Remote)',
              url: remoteUrl,
            ),
            const SizedBox(height: 12),
            _UrlQrCard(
              title: 'TV / Laptop Player',
              url: tvUrl,
            ),
          ],
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Queue (${_queue.length}/${_server.maxSongs})',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (_queue.isNotEmpty)
                TextButton(
                  onPressed: _server.clearQueue,
                  child: const Text('Clear'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (_queue.isEmpty)
            const Text('No songs yet. Open the remote URL on a phone to add songs.')
          else
            ..._queue.asMap().entries.map((entry) {
              final index = entry.key;
              final song = entry.value;
              return Card(
                color: const Color(0xFF1D2D50),
                child: ListTile(
                  title: Text(
                    index == 0 ? 'Now playing: ${song.title}' : '$index. ${song.title}',
                  ),
                  subtitle: Text(song.id),
                  trailing: TextButton(
                    onPressed: () => _server.skipOrRemove(song.uid),
                    child: Text(index == 0 ? 'Skip' : 'Remove'),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _UrlQrCard extends StatelessWidget {
  const _UrlQrCard({
    required this.title,
    required this.url,
  });

  final String title;
  final String url;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: const Color(0xFF1D2D50),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              color: Colors.white,
              padding: const EdgeInsets.all(6),
              child: QrImageView(
                data: url,
                size: 96,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  SelectableText(
                    url,
                    style: const TextStyle(
                      color: Color(0xFFFFD60A),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
