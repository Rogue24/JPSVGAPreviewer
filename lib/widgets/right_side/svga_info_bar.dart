import 'package:flutter/widgets.dart';
import 'document_toolbar.dart';

/// Kept as the existing page's entry point while both toolbar backends share UI.
class SVGAInfoBar extends StatelessWidget {
  const SVGAInfoBar({super.key});

  @override
  Widget build(BuildContext context) => const DocumentToolbar();
}
