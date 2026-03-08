import 'package:flutter/material.dart';

class NoPermission extends StatelessWidget {
  const NoPermission({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            Icons.lock_outline_rounded,
            size: 100,
            color: Colors.grey.withAlpha(120),
          ),
          const SizedBox(height: 12),

          const Text(
            'You do not have permission to view this page',
          ),
        ],
      ),
    );
  }
}