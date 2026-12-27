import 'package:flutter/material.dart';

class NawaShimmer extends StatefulWidget {
  const NawaShimmer({super.key, required this.child});
  final Widget child;
  @override
  State<NawaShimmer> createState() => _NawaShimmerState();
}
class _NawaShimmerState extends State<NawaShimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this, duration: const Duration(milliseconds: 1350),
  )..repeat();
  @override
  void dispose() { _controller.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final base = dark ? const Color(0xFF263746) : const Color(0xFFE5EBF0);
    final glow = dark ? const Color(0xFF394E60) : const Color(0xFFF7F9FB);
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (bounds) {
          final shift = -1.2 + 2.4 * _controller.value;
          return LinearGradient(
            begin: Alignment(shift, 0), end: Alignment(shift + 1.2, 0),
            colors: [base, glow, base], stops: const [0.12, 0.5, 0.88],
          ).createShader(bounds);
        },
        child: child,
      ),
      child: widget.child,
    );
  }
}
class _NawaSkeletonBlock extends StatelessWidget {
  const _NawaSkeletonBlock({this.width, this.height = 11, this.radius = 7});
  final double? width;
  final double height;
  final double radius;
  @override
  Widget build(BuildContext context) => Container(
    width: width, height: height,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}
class NawaFeedSkeleton extends StatelessWidget {
  const NawaFeedSkeleton({super.key, this.count = 3});
  final int count;
  @override
  Widget build(BuildContext context) => NawaShimmer(child: Column(
    children: List.generate(count, (index) => Container(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 14, 14, 13),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(bottom: BorderSide(color: Theme.of(context).dividerColor)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const _NawaSkeletonBlock(width: 42, height: 42, radius: 24),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: const [
            _NawaSkeletonBlock(width: 106, height: 12),
            SizedBox(width: 8),
            _NawaSkeletonBlock(width: 74, height: 9),
          ]),
          const SizedBox(height: 12),
          const _NawaSkeletonBlock(height: 10),
          const SizedBox(height: 8),
          const _NawaSkeletonBlock(width: 252, height: 10),
          if (index.isOdd) ...[
            const SizedBox(height: 12),
            const AspectRatio(aspectRatio: 16 / 9, child: _NawaSkeletonBlock(radius: 13)),
          ],
          const SizedBox(height: 14),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: const [
            _NawaSkeletonBlock(width: 36, height: 9),
            _NawaSkeletonBlock(width: 36, height: 9),
            _NawaSkeletonBlock(width: 36, height: 9),
            _NawaSkeletonBlock(width: 36, height: 9),
          ]),
        ])),
      ]),
    )),
  ));
}
class NawaReelsSkeleton extends StatelessWidget {
  const NawaReelsSkeleton({super.key});
  @override
  Widget build(BuildContext context) => NawaShimmer(child: Padding(
    padding: const EdgeInsets.all(12),
    child: Column(children: [
      const AspectRatio(aspectRatio: 16 / 9, child: _NawaSkeletonBlock(radius: 16)),
      const SizedBox(height: 14),
      Row(children: const [
        _NawaSkeletonBlock(width: 40, height: 40, radius: 24),
        SizedBox(width: 10),
        Expanded(child: _NawaSkeletonBlock(height: 12)),
      ]),
      const SizedBox(height: 12),
      const _NawaSkeletonBlock(height: 10),
    ]),
  ));
}
class NawaProfileSkeleton extends StatelessWidget {
  const NawaProfileSkeleton({super.key});
  @override
  Widget build(BuildContext context) => NawaShimmer(child: ListView(
    physics: const NeverScrollableScrollPhysics(),
    children: const [
      AspectRatio(aspectRatio: 16 / 5, child: _NawaSkeletonBlock(radius: 0)),
      Padding(
        padding: EdgeInsetsDirectional.fromSTEB(16, 0, 16, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _NawaSkeletonBlock(width: 76, height: 76, radius: 40),
          SizedBox(height: 12),
          _NawaSkeletonBlock(width: 150, height: 14),
          SizedBox(height: 9),
          _NawaSkeletonBlock(width: 104, height: 10),
        ]),
      ),
      NawaFeedSkeleton(count: 2),
    ],
  ));
}
class NawaCompactSkeleton extends StatelessWidget {
  const NawaCompactSkeleton({super.key, this.rows = 2});
  final int rows;
  @override
  Widget build(BuildContext context) => NawaShimmer(child: Column(
    children: List.generate(rows, (index) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const _NawaSkeletonBlock(height: 11),
        const SizedBox(height: 8),
        _NawaSkeletonBlock(width: index.isEven ? 210 : 160, height: 10),
      ]),
    )),
  ));
}
