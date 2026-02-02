import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

class EmployeeListSkeletonLoader extends StatelessWidget {
  const EmployeeListSkeletonLoader({super.key});

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        EmployeeListSkeletonCard(),
        EmployeeListSkeletonCard(),
        EmployeeListSkeletonCard(),
        EmployeeListSkeletonCard(),
        EmployeeListSkeletonCard(),
        EmployeeListSkeletonCard(),
      ],
    );
  }
}

class EmployeeListSkeletonCard extends StatelessWidget {
  const EmployeeListSkeletonCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
      ),
      margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 16),
      child: Shimmer.fromColors(
        baseColor: Colors.grey.withAlpha(140),
        highlightColor: Colors.grey.withAlpha(50),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.grey.withAlpha(127),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FractionallySizedBox(
                          widthFactor: 0.7,
                          child: Container(
                            height: 16,
                            decoration: BoxDecoration(
                              color: Colors.grey.withAlpha(127),
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        FractionallySizedBox(
                          widthFactor: 0.3,
                          child: Container(
                            height: 10,
                            decoration: BoxDecoration(
                              color: Colors.grey.withAlpha(127),
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        FractionallySizedBox(
                          widthFactor: 0.4,
                          child: Container(
                            height: 10,
                            decoration: BoxDecoration(
                              color: Colors.grey.withAlpha(127),
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                ],
              ),

              const SizedBox(height: 10),

              Container(
                width: double.infinity,
                height: 60,
                decoration: BoxDecoration(
                  color: Colors.grey.withAlpha(127),
                  borderRadius: BorderRadius.circular(10),
                ),
              )
            ],
          ),
        ),
      ),
    );
  }
}


