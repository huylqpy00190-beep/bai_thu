import 'package:flutter/material.dart';

class LookupDropdown extends StatelessWidget {
  final String label;
  final int? value;
  final List<Map<String, dynamic>> options;
  final String idKey, labelKey;
  final ValueChanged<int?> onChanged;
  const LookupDropdown({super.key, required this.label, required this.value, required this.options,
    required this.onChanged, this.idKey = 'id', this.labelKey = 'name'});

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<int>(
    value: value, decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
    items: options.map((item) => DropdownMenuItem<int>(
      value: int.tryParse('${item[idKey]}'),
      child: Text('${item[labelKey] ?? ''}'),
    )).toList(),
    onChanged: onChanged,
  );
}
