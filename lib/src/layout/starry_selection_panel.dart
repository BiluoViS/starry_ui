import 'package:flutter/material.dart';

import '../inputs/starry_search_input.dart';
import '../theme/starry_tokens.dart';

/// A bounded picker with one independently scrolling result list.
/// The host owns queries, pagination, selection and the closing action.
class StarrySelectionPanel extends StatelessWidget {
  const StarrySelectionPanel({
    super.key,
    required this.search,
    required this.results,
    this.header,
    this.feedback,
    this.footer,
  });
  final StarrySearchInput search;
  final Widget results;
  final Widget? header, feedback, footer;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).extension<StarryTokens>()!;
    return LayoutBuilder(
      builder: (context, bounds) {
        assert(
          bounds.hasBoundedHeight,
          'A selection panel needs a bounded viewport.',
        );
        // Keep the search field reachable when filters wrap or a keyboard
        // reduces the viewport. Only oversized accessory areas scroll.
        final extras = [header, feedback].nonNulls.length;
        final accessoryLimit = bounds.maxHeight / (extras == 2 ? 6 : 4);
        Widget region(Widget child, double limit, {bool gap = false}) =>
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: limit),
              child: SingleChildScrollView(
                primary: false,
                padding: gap
                    ? EdgeInsets.symmetric(vertical: t.spacing.s1)
                    : null,
                child: child,
              ),
            );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (header != null) region(header!, accessoryLimit, gap: true),
            region(search, bounds.maxHeight / 3),
            if (feedback != null) region(feedback!, accessoryLimit, gap: true),
            Expanded(child: results),
            if (footer != null) region(footer!, bounds.maxHeight / 4),
          ],
        );
      },
    );
  }
}
