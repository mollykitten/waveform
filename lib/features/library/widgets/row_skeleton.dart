import 'package:flutter/material.dart';

import '../../../shared/ui/ui.dart';
import 'page_parts.dart';

/// Where rows of tracks, people or sets will be.
class RowSkeletons extends StatelessWidget {
  const RowSkeletons({
    super.key,
    required this.count,
    this.lead = true,
    this.cover = 36,
    this.round = false,
    this.height,
  });

  final int count;

  /// Leaves room for the number of a track row.
  final bool lead;
  final double cover;
  final bool round;

  /// That of a track row by default.
  final double? height;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < count; i++)
        SizedBox(
          height: height ?? trackRowExtent(context),
          child: Row(
            children: [
              if (lead) const SizedBox(width: 42),
              WaveSkeleton(width: cover, height: cover, circle: round),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 7,
                  children: [
                    // Uneven, like the titles they stand for.
                    WaveSkeleton(width: 120 + (i * 53 % 90), height: 12),
                    WaveSkeleton(width: 70 + (i * 37 % 50), height: 10),
                  ],
                ),
              ),
              if (lead) const WaveSkeleton(width: 32, height: 10),
            ],
          ),
        ),
    ],
  );
}
