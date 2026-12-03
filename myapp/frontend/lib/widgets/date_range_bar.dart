import 'package:flutter/material.dart';

class DateRangeBar extends StatelessWidget {
  final DateTimeRange range;
  final ValueChanged<DateTimeRange> onChanged;
  const DateRangeBar({super.key, required this.range, required this.onChanged});

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    icon: const Icon(Icons.date_range),
    label: Text('${range.start.day.toString().padLeft(2,'0')}/${range.start.month.toString().padLeft(2,'0')}/${range.start.year} – ${range.end.day.toString().padLeft(2,'0')}/${range.end.month.toString().padLeft(2,'0')}/${range.end.year}'),
    onPressed: () async {
      final picked = await showDateRangePicker(context: context, firstDate: DateTime(2020), lastDate: DateTime.now(), initialDateRange: range);
      if (picked != null) onChanged(picked);
    },
  );
}
