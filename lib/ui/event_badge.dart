import 'package:material_ui/material_ui.dart';

import '../domain/event.dart';

class EventBadge extends StatelessWidget {
  const EventBadge({super.key, required this.kind});

  final EventKind kind;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (glyph, paper, ink) = switch (kind) {
      EventKind.birthday => (
        Icons.cake_rounded,
        colors.primaryContainer,
        colors.onPrimaryContainer,
      ),
      EventKind.anniversary => (
        Icons.favorite_rounded,
        colors.tertiaryContainer,
        colors.onTertiaryContainer,
      ),
      EventKind.other => (
        Icons.star_rounded,
        colors.secondaryContainer,
        colors.onSecondaryContainer,
      ),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: paper,
        borderRadius: BorderRadius.circular(15),
      ),
      child: SizedBox(
        width: 44,
        height: 44,
        child: Icon(glyph, color: ink, size: 22, semanticLabel: kind.label),
      ),
    );
  }
}
