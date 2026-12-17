import 'package:flutter/material.dart';

import '../models/school_class.dart';

/// "Class" with a dropdown of the teacher's classes, by name. Tapping it
/// lists the classes in place; choosing one calls [onChanged] with its id.
class ClassDropdown extends StatelessWidget {
  const ClassDropdown({
    super.key,
    required this.classes,
    required this.selectedId,
    required this.onChanged,
  });

  final List<SchoolClass> classes;

  /// The id of the class shown, or null if none is chosen yet.
  final String? selectedId;

  /// Called with the id of a class other than [selectedId].
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Text('Class', style: TextStyle(fontWeight: FontWeight.w600)),
      const SizedBox(width: 16),
      Expanded(
        child: DropdownButtonFormField<String>(
          // A new key when the screen changes the class itself, so the field
          // shows that class rather than the one it started with.
          key: ValueKey(selectedId),
          initialValue: selectedId,
          isExpanded: true,
          decoration: const InputDecoration(
            isDense: true,
            border: OutlineInputBorder(),
          ),
          items: [
            for (final c in classes)
              DropdownMenuItem(
                value: c.id,
                child: Text(c.name, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (id) {
            if (id != null && id != selectedId) onChanged(id);
          },
        ),
      ),
    ],
  );
}
