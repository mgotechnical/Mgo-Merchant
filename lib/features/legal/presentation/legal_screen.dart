import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../shared/widgets/headers.dart';
import '../../../shared/widgets/states.dart';

/// The documents are bundled, so they can be read before signing in and without
/// a connection. `tool/build_legal_pages.py` makes the web copies from them.
enum LegalDocument {
  privacy('Privacy policy', 'assets/legal/privacy-policy.md'),
  terms('Terms and conditions', 'assets/legal/terms.md');

  const LegalDocument(this.title, this.asset);
  final String title;
  final String asset;
}

class LegalScreen extends StatefulWidget {
  const LegalScreen(this.document, {super.key});

  final LegalDocument document;

  @override
  State<LegalScreen> createState() => _LegalScreenState();
}

class _LegalScreenState extends State<LegalScreen> {
  late final Future<String> _text = rootBundle.loadString(
    widget.document.asset,
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: HubAppBar(title: widget.document.title),
    body: FutureBuilder(
      future: _text,
      builder: (context, snapshot) {
        final data = snapshot.data;
        if (data == null) return const SkeletonList();
        return SelectionArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.page),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _blocks(context, data),
            ),
          ),
        );
      },
    ),
  );

  /// Understands only what the two documents use: headings, bullets and
  /// paragraphs. The title is already in the app bar.
  List<Widget> _blocks(BuildContext context, String source) {
    final text = Theme.of(context).textTheme;
    Widget gap(Widget child, {double top = 0, double bottom = AppSpacing.md}) =>
        Padding(
          padding: EdgeInsets.only(top: top, bottom: bottom),
          child: child,
        );
    return [
      for (final line in source.split('\n').map((line) => line.trim()))
        if (line.startsWith('## '))
          gap(
            Semantics(
              header: true,
              child: Text(line.substring(3), style: text.titleMedium),
            ),
            top: AppSpacing.md,
            bottom: AppSpacing.sm,
          )
        else if (line.startsWith('- '))
          gap(
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('•  ', style: TextStyle(color: AppColors.goldInk)),
                Expanded(
                  child: Text(line.substring(2), style: text.bodyMedium),
                ),
              ],
            ),
            bottom: AppSpacing.sm,
          )
        else if (line.isNotEmpty && !line.startsWith('# '))
          gap(Text(line, style: text.bodyMedium)),
    ];
  }
}
