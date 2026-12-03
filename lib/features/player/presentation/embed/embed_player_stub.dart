import 'package:flutter/material.dart';

/// Fallback used on platforms without an embedded web view implementation.
class EmbedPlayer extends StatelessWidget {
  const EmbedPlayer({super.key, required this.url});

  final String url;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: Colors.black,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Pemutar tidak didukung di perangkat ini.\n$url',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ),
        ),
      );
}
