import 'package:flutter/material.dart';

class FilterSheetHeader extends StatelessWidget {
  const FilterSheetHeader({super.key, required this.title, this.onClose});

  final String title;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
        ),
        if (onClose != null)
          IconButton(
            tooltip: 'Fechar filtros',
            onPressed: onClose,
            icon: const Icon(Icons.close),
          ),
      ],
    );
  }
}

class FilterSheetActions extends StatelessWidget {
  const FilterSheetActions({
    super.key,
    required this.clearLabel,
    required this.applyLabel,
    required this.onClear,
    required this.onApply,
  });

  final String clearLabel;
  final String applyLabel;
  final VoidCallback onClear;
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(onPressed: onClear, child: Text(clearLabel)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: FilledButton(onPressed: onApply, child: Text(applyLabel)),
        ),
      ],
    );
  }
}

class FilterTagData {
  const FilterTagData({required this.label, required this.onDeleted});

  final String label;
  final VoidCallback onDeleted;
}

class FilterTags extends StatelessWidget {
  const FilterTags({super.key, required this.tags});

  final List<FilterTagData> tags;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Wrap(
        spacing: 8,
        runSpacing: 0,
        children: tags
            .map(
              (tag) => InputChip(
                label: Text(tag.label),
                deleteIcon: const Icon(Icons.close, size: 18),
                onDeleted: tag.onDeleted,
                visualDensity: VisualDensity.compact,
              ),
            )
            .toList(),
      ),
    );
  }
}
