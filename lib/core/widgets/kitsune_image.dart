import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

/// Poster/image widget with a persistent disk cache.
///
/// Falls back to [fallback] (usually a gradient or placeholder) while the
/// image is loading and when it fails, so layouts never collapse.
class KitsuneImage extends StatelessWidget {
  const KitsuneImage({
    required this.url,
    this.fit = BoxFit.cover,
    this.fallback,
    this.memCacheWidth,
    this.alignment = Alignment.center,
    super.key,
  });

  final String? url;
  final BoxFit fit;
  final Widget? fallback;
  final int? memCacheWidth;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final source = url?.trim();
    final empty = fallback ?? const SizedBox.shrink();
    if (source == null || source.isEmpty) return empty;
    return CachedNetworkImage(
      imageUrl: source,
      fit: fit,
      alignment: alignment,
      memCacheWidth: memCacheWidth,
      fadeInDuration: const Duration(milliseconds: 180),
      fadeOutDuration: const Duration(milliseconds: 90),
      placeholder: (_, __) => empty,
      errorWidget: (_, __, ___) => empty,
    );
  }
}
