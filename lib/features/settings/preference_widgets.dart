import 'package:flutter/material.dart';

import '../../domain/models/filter_rules.dart';

List<String> splitTerms(String text) => text
    .split(',')
    .map((s) => s.trim().toLowerCase())
    .where((s) => s.isNotEmpty)
    .toSet()
    .toList();

class MatchModeControl extends StatelessWidget {
  const MatchModeControl({
    super.key,
    required this.value,
    required this.onChanged,
  });
  final MatchMode value;
  final ValueChanged<MatchMode> onChanged;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: SegmentedButton<MatchMode>(
      segments: const [
        ButtonSegment(
          value: MatchMode.any,
          label: Text('Any · OR'),
          icon: Icon(Icons.call_split, size: 16),
        ),
        ButtonSegment(
          value: MatchMode.all,
          label: Text('All · AND'),
          icon: Icon(Icons.join_inner, size: 16),
        ),
      ],
      selected: {value},
      showSelectedIcon: false,
      onSelectionChanged: (values) => onChanged(values.single),
      style: const ButtonStyle(visualDensity: VisualDensity.compact),
    ),
  );
}

class TermsEditor extends StatelessWidget {
  const TermsEditor({
    super.key,
    required this.label,
    required this.values,
    required this.controller,
    required this.onChanged,
    required this.onTyping,
    required this.inputKey,
  });
  final String label;
  final List<String> values;
  final TextEditingController controller;
  final ValueChanged<List<String>> onChanged;
  final VoidCallback onTyping;
  final Key inputKey;
  void add() {
    final added = splitTerms(controller.text);
    if (added.isEmpty) return;
    controller.clear();
    onChanged({...values, ...added}.toList());
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Wrap(
        spacing: 6,
        runSpacing: 4,
        children: values
            .map(
              (term) => InputChip(
                label: Text(term),
                onDeleted: () => onChanged([...values]..remove(term)),
                deleteButtonTooltipMessage: 'Remove $term',
                visualDensity: VisualDensity.compact,
              ),
            )
            .toList(),
      ),
      if (values.isNotEmpty) const SizedBox(height: 10),
      TextField(
        key: inputKey,
        controller: controller,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => add(),
        onChanged: (_) => onTyping(),
        decoration: InputDecoration(
          labelText: label,
          hintText: 'Type a word or phrase',
          suffixIcon: IconButton(
            tooltip: 'Add keyword',
            onPressed: add,
            icon: const Icon(Icons.add_circle_outline),
          ),
        ),
      ),
    ],
  );
}

class ScoreStepper extends StatelessWidget {
  const ScoreStepper({super.key, required this.value, required this.onChanged});
  final int value;
  final ValueChanged<int> onChanged;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Minimum match score',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 3),
            Text(
              'Title +3 · Description +1',
              style: TextStyle(
                fontSize: 11,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      IconButton(
        tooltip: 'Decrease minimum score',
        onPressed: value > 1 ? () => onChanged(value - 1) : null,
        icon: const Icon(Icons.remove_circle_outline),
      ),
      Semantics(
        label: 'Minimum score $value',
        child: Text(
          '$value',
          style: const TextStyle(
            fontFamily: 'Outfit',
            fontWeight: FontWeight.w700,
            fontSize: 20,
          ),
        ),
      ),
      IconButton(
        tooltip: 'Increase minimum score',
        onPressed: value < 100 ? () => onChanged(value + 1) : null,
        icon: const Icon(Icons.add_circle_outline),
      ),
    ],
  );
}
