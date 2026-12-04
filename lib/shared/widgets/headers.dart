import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_spacing.dart';
import '../../core/config/app_mode.dart';
import 'buttons.dart';

/// Makes it obvious that nothing on screen is real merchant data.
class SampleDataBadge extends StatelessWidget {
  const SampleDataBadge({super.key, this.onDark = false});

  final bool onDark;

  @override
  Widget build(BuildContext context) {
    if (!isSampleMode) return const SizedBox.shrink();
    final color = onDark ? AppColors.goldLight : AppColors.goldInk;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: onDark
            ? Colors.white.withValues(alpha: 0.1)
            : AppColors.goldTint,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.science_outlined, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            'Sample data',
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}

/// Thin sweeping light arcs used on the dark headers.
class LightArcsPainter extends CustomPainter {
  const LightArcsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final glow = Paint()
      ..shader =
          const RadialGradient(
            colors: [Color(0x33C9A227), Color(0x00C9A227)],
          ).createShader(
            Rect.fromCircle(center: Offset(w, h * 0.75), radius: w * 0.8),
          );
    canvas.drawRect(Offset.zero & size, glow);

    Paint line(double alpha, double width) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..shader = LinearGradient(
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
        colors: [
          AppColors.goldLight.withValues(alpha: 0),
          AppColors.goldLight.withValues(alpha: alpha),
          AppColors.goldLight.withValues(alpha: 0),
        ],
      ).createShader(Offset.zero & size);

    for (var i = 0; i < 6; i++) {
      final shift = i * w * 0.06;
      canvas.drawPath(
        Path()
          ..moveTo(w * 0.28 + shift, h * 1.05)
          ..cubicTo(
            w * 0.62 + shift,
            h * 0.82,
            w * 0.76 + shift * 0.8,
            h * 0.5,
            w * 0.78 + shift * 0.7,
            -h * 0.05,
          ),
        line(0.6 - i * 0.07, i.isEven ? 1.8 : 0.9),
      );
    }
    for (var i = 0; i < 3; i++) {
      canvas.drawPath(
        Path()
          ..moveTo(-w * 0.1, h * (0.82 + i * 0.05))
          ..quadraticBezierTo(
            w * 0.45,
            h * (0.62 + i * 0.07),
            w * 1.1,
            h * (0.9 + i * 0.03),
          ),
        line(0.4 - i * 0.1, 1),
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Green gradient panel with light arcs.
class HeroPanel extends StatelessWidget {
  const HeroPanel({super.key, required this.child, this.borderRadius});

  final Widget child;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: borderRadius ?? BorderRadius.zero,
    child: DecoratedBox(
      decoration: const BoxDecoration(gradient: AppColors.headerGradient),
      child: CustomPaint(painter: const LightArcsPainter(), child: child),
    ),
  );
}

/// Dark hero with a rounded white sheet that holds the form.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
    this.sheetColor = AppColors.card,
  });

  final String title;
  final String subtitle;
  final Widget child;

  /// The sheet below the header; cards need the page colour behind them.
  final Color sheetColor;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.royal,
        body: DecoratedBox(
          decoration: const BoxDecoration(gradient: AppColors.headerGradient),
          child: CustomScrollView(
            physics: const ClampingScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverToBoxAdapter(
                child: ClipRect(
                  child: Stack(
                    children: [
                      const Positioned.fill(child: _HeaderPhoto()),
                      CustomPaint(
                        painter: const LightArcsPainter(),
                        child: SafeArea(
                          bottom: false,
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              AppSpacing.xl,
                              keyboardOpen ? AppSpacing.lg : 36,
                              AppSpacing.xl,
                              AppSpacing.xl,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(14),
                                      child: Image.asset(
                                        'assets/images/mgo_logo.jpg',
                                        width: 52,
                                        height: 52,
                                        semanticLabel: 'My Gold Online',
                                      ),
                                    ),
                                    const Spacer(),
                                    const SampleDataBadge(onDark: true),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.xl),
                                Semantics(
                                  header: true,
                                  child: Text(
                                    title,
                                    style: text.displaySmall?.copyWith(
                                      color: AppColors.onDark,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                FractionallySizedBox(
                                  widthFactor: 0.7,
                                  child: Text(
                                    subtitle,
                                    style: text.bodyLarge?.copyWith(
                                      color: AppColors.onDark,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.md),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Sized to its content so it can never overflow; the sliver
              // below carries the white down to the bottom edge.
              SliverToBoxAdapter(
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: sheetColor,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(AppRadius.sheet),
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: child,
                    ),
                  ),
                ),
              ),
              // Starts a pixel higher than the sheet ends so no seam shows.
              SliverFillRemaining(
                hasScrollBody: false,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      top: -1,
                      bottom: 0,
                      left: 0,
                      right: 0,
                      child: ColoredBox(color: sheetColor),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Jewellery photograph fading into the green header.
class _HeaderPhoto extends StatelessWidget {
  const _HeaderPhoto();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Align(
      alignment: Alignment.centerRight,
      child: FractionallySizedBox(
        widthFactor: 0.72,
        heightFactor: 1,
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (bounds) => const LinearGradient(
            colors: [Colors.transparent, Colors.black54, Colors.black],
            stops: [0, 0.45, 1],
          ).createShader(bounds),
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (bounds) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.transparent,
                Colors.black,
                Colors.black,
                Colors.transparent,
              ],
              stops: [0, 0.3, 0.75, 1],
            ).createShader(bounds),
            child: Image.asset(
              'assets/images/samples/necklace_gold.jpg',
              fit: BoxFit.cover,
              opacity: const AlwaysStoppedAnimation(0.85),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Tab screen layout: a green header with an ivory sheet holding the content.
class HeroLayout extends StatelessWidget {
  const HeroLayout({
    super.key,
    required this.title,
    required this.body,
    this.actions = const [],
    this.header = const [],
  });

  final String title;
  final List<Widget> actions;

  /// Extra controls under the title, on the green area.
  final List<Widget> header;
  final Widget body;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light,
    child: DecoratedBox(
      decoration: const BoxDecoration(gradient: AppColors.headerGradient),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRect(
            child: CustomPaint(
              painter: const LightArcsPainter(),
              child: SafeArea(
                bottom: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.page,
                        AppSpacing.md,
                        AppSpacing.md,
                        AppSpacing.md,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SampleDataBadge(onDark: true),
                                const SizedBox(height: AppSpacing.xs),
                                Semantics(
                                  header: true,
                                  child: Text(
                                    title,
                                    style: const TextStyle(
                                      fontFamily: 'PlayfairDisplay',
                                      fontSize: 30,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.onDark,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          ...actions,
                        ],
                      ),
                    ),
                    ...header,
                    const SizedBox(height: AppSpacing.md),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppRadius.sheet),
              ),
              child: Material(color: AppColors.background, child: body),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Green app bar for pushed screens, carrying the sample marker.
class HubAppBar extends StatelessWidget implements PreferredSizeWidget {
  const HubAppBar({super.key, required this.title, this.actions, this.onBack});

  final String title;
  final List<Widget>? actions;
  final VoidCallback? onBack;

  static const _corners = BorderRadius.vertical(bottom: Radius.circular(24));

  @override
  Size get preferredSize => const Size.fromHeight(68);

  @override
  Widget build(BuildContext context) => AppBar(
    toolbarHeight: 68,
    leadingWidth: 64,
    backgroundColor: Colors.transparent,
    foregroundColor: AppColors.onDark,
    systemOverlayStyle: SystemUiOverlayStyle.light,
    shape: const RoundedRectangleBorder(borderRadius: _corners),
    flexibleSpace: const HeroPanel(
      borderRadius: _corners,
      child: SizedBox.expand(),
    ),
    leading: onBack != null || Navigator.of(context).canPop()
        ? Center(child: CircleBackButton(onDark: true, onPressed: onBack))
        : null,
    title: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontFamily: 'PlayfairDisplay',
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.onDark,
          ),
        ),
        if (isSampleMode)
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: SampleDataBadge(onDark: true),
          ),
      ],
    ),
    actions: actions,
  );
}
