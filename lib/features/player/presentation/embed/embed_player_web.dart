// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use

import 'dart:html' as html;
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';

/// Web implementation that renders the Anizen player inside an iframe.
class EmbedPlayer extends StatefulWidget {
  const EmbedPlayer({super.key, required this.url});

  final String url;

  @override
  State<EmbedPlayer> createState() => _EmbedPlayerState();
}

class _EmbedPlayerState extends State<EmbedPlayer> {
  late final String _viewType =
      'kitsune-player-${DateTime.now().microsecondsSinceEpoch}-${identityHashCode(this)}';
  late final html.IFrameElement _frame = _createFrame();

  html.IFrameElement _createFrame() {
    final frame = html.IFrameElement()
      ..src = widget.url
      ..style.border = 'none'
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.backgroundColor = '#000000'
      ..allowFullscreen = true
      ..referrerPolicy = 'no-referrer-when-downgrade';
    frame.setAttribute(
      'allow',
      'autoplay; fullscreen; encrypted-media; picture-in-picture',
    );
    return frame;
  }

  @override
  void initState() {
    super.initState();
    ui_web.platformViewRegistry.registerViewFactory(
      _viewType,
      (int viewId) => _frame,
    );
  }

  @override
  void didUpdateWidget(covariant EmbedPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _frame.src = widget.url;
    }
  }

  @override
  Widget build(BuildContext context) => HtmlElementView(viewType: _viewType);
}
