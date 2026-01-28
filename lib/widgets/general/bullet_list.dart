import 'package:flutter/material.dart';

class BulletList extends StatelessWidget {
  final List<String> items;
  final Color? color;

  const BulletList({required this.items, required this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: items.map((e) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Icon(Icons.circle, size: 8, color: color),
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(e, style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: color,
              ))),
            ],
          ),
        )).toList()
    );
  }
}