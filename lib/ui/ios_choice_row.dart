import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';

class IosChoiceRow<T> extends StatelessWidget {
  const IosChoiceRow({
    super.key,
    required this.title,
    required this.values,
    required this.value,
    required this.label,
    required this.onChanged,
  });

  final String title;
  final List<T> values;
  final T value;
  final String Function(T) label;
  final ValueChanged<T> onChanged;

  Future<void> _choose(BuildContext context) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final index = await showCupertinoModalPopup<int>(
      context: context,
      semanticsDismissible: true,
      builder: (_) => _ChoiceSheet(
        title: title,
        labels: values.map(label).toList(),
        initialIndex: values.indexOf(value),
      ),
    );
    if (index != null && context.mounted) onChanged(values[index]);
  }

  @override
  Widget build(BuildContext context) => CupertinoListTile(
    title: Text(title),
    additionalInfo: Text(label(value)),
    trailing: const CupertinoListTileChevron(),
    onTap: () => _choose(context),
  );
}

class _ChoiceSheet extends StatefulWidget {
  const _ChoiceSheet({
    required this.title,
    required this.labels,
    required this.initialIndex,
  });
  final String title;
  final List<String> labels;
  final int initialIndex;

  @override
  State<_ChoiceSheet> createState() => _ChoiceSheetState();
}

class _ChoiceSheetState extends State<_ChoiceSheet> {
  late final _wheel = FixedExtentScrollController(
    initialItem: widget.initialIndex,
  );

  @override
  void dispose() {
    _wheel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height;
    final itemExtent = math.max(
      44.0,
      MediaQuery.textScalerOf(context).scale(24) + 12,
    );
    return Container(
      height: math.min(300.0, height * 0.75),
      color: CupertinoColors.systemBackground.resolveFrom(context),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                CupertinoButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('取消'),
                ),
                Flexible(
                  child: Text(
                    widget.title,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                CupertinoButton(
                  onPressed: () => Navigator.pop(context, _wheel.selectedItem),
                  child: const Text('完成'),
                ),
              ],
            ),
            Expanded(
              child: CupertinoPicker(
                scrollController: _wheel,
                itemExtent: itemExtent,
                onSelectedItemChanged: null,
                children: [
                  for (final label in widget.labels) Center(child: Text(label)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
