import 'package:flutter/material.dart';

class KpiCard extends StatelessWidget {
  final String title, value, caption;
  final IconData icon;
  final Color color;
  const KpiCard({super.key, required this.title, required this.value, required this.icon,
    this.color = Colors.indigo, this.caption = ''});

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Row(children: [
        CircleAvatar(backgroundColor: color.withValues(alpha: .12), child: Icon(icon, color: color)),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 4),
          Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
          if (caption.isNotEmpty) Text(caption, style: Theme.of(context).textTheme.bodySmall),
        ])),
      ]),
    ),
  );
}
