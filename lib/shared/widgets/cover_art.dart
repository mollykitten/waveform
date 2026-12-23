import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../app/theme/wave_colors.dart';
import '../../app/theme/wave_shape.dart';
import '../../core/cache/image_cache.dart';

/// Обложка трека/подборки. Если есть [imageUrl] — грузим реальный арт
/// (cached_network_image); placeholder/ошибка → детерминированная процедурная
/// обложка из seed (она же — offline-режим на моках).
class CoverArt extends StatelessWidget {
  const CoverArt({
    super.key,
    required this.seed,
    this.imageUrl,
    this.size = 160,
    this.circular = false,
    this.radius,
  });

  final String seed;
  final String? imageUrl;

  /// Side of the square; null fills the parent.
  final double? size;
  final bool circular;

  /// Corners; by default those of a thumbnail or of a grid cover, by [size].
  final double? radius;

  /// The corners as drawn.
  double get corner {
    final side = size;
    if (circular) return (side ?? 0) / 2;
    if (radius != null) return radius!;
    return side != null && side <= 64
        ? WaveShape.radiusThumb
        : WaveShape.radiusCover;
  }

  @override
  Widget build(BuildContext context) {
    final side = size;
    final h = seed.hashCode;
    // Muted tones near the page: a missing cover must not outshine real ones.
    final light = Theme.of(context).brightness == Brightness.light;
    Color tone(int hue, double saturation, double lightness) =>
        HSLColor.fromAHSL(
          1,
          (hue % 360).toDouble(),
          saturation,
          lightness,
        ).toColor();
    final base = light ? tone(h, 0.28, 0.84) : tone(h, 0.18, 0.2);
    final tint = light ? tone(h >> 3, 0.3, 0.74) : tone(h >> 3, 0.22, 0.28);

    final procedural = CustomPaint(
      size: side == null ? Size.infinite : Size.square(side),
      painter: _CoverPainter(seed: h, base: base, tint: tint),
    );

    final hasImage = imageUrl != null && imageUrl!.isNotEmpty;
    final Widget content = hasImage
        ? CachedNetworkImage(
            imageUrl: imageUrl!,
            cacheManager: waveformImageCache,
            width: side ?? double.infinity,
            height: side ?? double.infinity,
            fit: BoxFit.cover,
            filterQuality: FilterQuality.medium,
            // Без fade-in: Hero-анимации (cover→hero) тогда не конкурируют
            // с opacity-fade'ом CachedNetworkImage'а. Placeholder процедурный —
            // мгновенная замена не «прыгает».
            fadeInDuration: Duration.zero,
            placeholder: (_, _) => procedural,
            errorWidget: (_, _, _) => procedural,
          )
        : procedural;

    return SizedBox(
      width: side,
      height: side,
      // A hairline keeps a white cover from melting into a white page.
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          shape: circular ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: circular ? null : BorderRadius.circular(corner),
          border: Border.all(
            color: context.colors.textHi.withValues(alpha: 0.1),
          ),
        ),
        child: circular
            ? ClipOval(child: content)
            : ClipRRect(
                borderRadius: BorderRadius.circular(corner),
                child: content,
              ),
      ),
    );
  }
}

class _CoverPainter extends CustomPainter {
  _CoverPainter({required this.seed, required this.base, required this.tint});

  final int seed;
  final Color base;
  final Color tint;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [base, tint],
        ).createShader(rect),
    );

    // Несколько диагональных полос — лёгкая текстура «релиза».
    final stripe = Paint()
      ..color = Colors.white.withValues(alpha: 0.03)
      ..strokeWidth = 1;
    final offset = (seed % 20) - 10;
    for (var x = -size.height + offset.toDouble(); x < size.width; x += 14) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x + size.height, size.height),
        stripe,
      );
    }
  }

  @override
  bool shouldRepaint(_CoverPainter old) =>
      old.seed != seed || old.base != base || old.tint != tint;
}
