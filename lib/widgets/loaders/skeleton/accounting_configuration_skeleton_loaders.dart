import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

class AccountingConfigSkeletonLoader extends StatelessWidget {
  const AccountingConfigSkeletonLoader({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (int i = 0; i < 3; i++) ...[
          Card(
            elevation: 0,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
            child: Shimmer.fromColors(
              baseColor: Colors.grey.withAlpha(140),
              highlightColor: Colors.grey.withAlpha(50),
              child: Container(
                width: double.infinity,
                height: 150,
                decoration: ShapeDecoration(
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  color: Colors.grey.withAlpha(127),
                ),
              ),
            ),
          )
        ],
      ],
    );
  }
}

class AccountingConfigCurrencySkeletonLoader extends StatelessWidget {
  const AccountingConfigCurrencySkeletonLoader({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (int i = 0; i < 7; i++) ...[
          Card(
            elevation: 0,
            shape: RoundedSuperellipseBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
            child: Shimmer.fromColors(
              baseColor: Colors.grey.withAlpha(140),
              highlightColor: Colors.grey.withAlpha(50),
              child: Container(
                width: double.infinity,
                height: 70,
                decoration: ShapeDecoration(
                  shape: RoundedSuperellipseBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  color: Colors.grey.withAlpha(127),
                ),
              ),
            ),
          )
        ],
      ],
    );
  }
}
