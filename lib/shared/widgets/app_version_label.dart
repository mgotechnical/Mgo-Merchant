import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../app/theme/app_colors.dart';

/// Centered footer.
///
/// Android uses the pubspec.yaml version (`1.3.0+3`).
/// iOS uses Info.plist: CFBundleShortVersionString and CFBundleVersion.
class AppVersionLabel extends StatelessWidget {
  const AppVersionLabel({super.key});

  static final Future<String> _version = PackageInfo.fromPlatform().then(
    _displayVersion,
  );

  static String _displayVersion(PackageInfo info) {
    final name = info.version.trim();
    final build = info.buildNumber.trim();
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      if (name.isEmpty) return build;
      if (build.isEmpty) return name;
      return '$name ($build)';
    }
    if (build.isEmpty) return name;
    return '$name+$build';
  }

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall?.copyWith(
      color: AppColors.inkMuted,
    );
    return FutureBuilder<String>(
      future: _version,
      builder: (context, snapshot) {
        final version = snapshot.data;
        if (version == null || version.isEmpty) return const SizedBox.shrink();
        return Text(
          'Version $version',
          textAlign: TextAlign.center,
          style: style,
        );
      },
    );
  }
}
