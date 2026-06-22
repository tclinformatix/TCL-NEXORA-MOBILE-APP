import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../forms/custom_text_form_field.dart';

class PaginationNavigationWidget extends StatelessWidget {

  final int currentPage;
  final int totalPages;
  final bool canGoPrevious;
  final bool canGoNext;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onFirst;
  final VoidCallback onLast;
  final void Function(int) jumpToPage;
  final TextEditingController jumpController;
  final bool isLoading;

  const PaginationNavigationWidget({super.key, required this.currentPage, required this.totalPages, required this.canGoPrevious, required this.canGoNext, required this.onPrevious, required this.onNext, required this.onFirst, required this.onLast, required this.jumpToPage, required this.isLoading, required this.jumpController});

  @override
  Widget build(BuildContext context) {
    jumpController.text = currentPage.toString();

    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          border: Border(
            top: BorderSide(
              color: Theme.of(context).dividerColor.withAlpha(90),
            ),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              spacing: 4,
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Go to first page',
                  onPressed: currentPage == 1
                      ? null
                      : () {
                    if (isLoading) return;
                    onFirst();
                  },
                  icon: const Icon(Icons.keyboard_double_arrow_left_rounded),
                ),

                // const SizedBox(width: 4),

                IconButton.filled(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Go to previous page',
                  onPressed: !canGoPrevious
                      ? null
                      : () {
                    if (isLoading) return;
                    onPrevious();
                  },
                  icon: Icon(
                    Icons.chevron_left_rounded,
                    color: canGoPrevious
                        ? Theme.of(context).colorScheme.surfaceContainerHighest
                        : Theme.of(context).colorScheme.onSurface.withAlpha(127),
                  ),
                ),

                const SizedBox(width: 8),

                Text("Page", style: Theme.of(context).textTheme.bodySmall,),

                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: CustomTextFormField(
                      onFieldSubmitted: isLoading
                          ? null
                          : (value) {
                        if (value == null || value.isEmpty) return;
                        final page = int.tryParse(value.trim());
                        if (page == null) return;
                        jumpToPage(page);
                      },
                      enabled: !isLoading,
                      controller: jumpController,
                      textStyle: Theme.of(context).textTheme.bodyMedium,
                      textInputType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      hint: 'Jump',
                      isDense: true,
                      maxLines: 1,
                    ),
                  ),
                ),

                Text("of $totalPages", style: Theme.of(context).textTheme.bodySmall,),

                const SizedBox(width: 8),

                IconButton.filled(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Go to next page',
                  onPressed: !canGoNext
                      ? null
                      : () {
                    if (isLoading) return;
                    onNext();
                  },
                  icon: Icon(
                    Icons.chevron_right_rounded,
                    color: canGoNext
                        ? Theme.of(context).colorScheme.surfaceContainerHighest
                        : Theme.of(context).colorScheme.onSurface.withAlpha(127),
                  ),
                ),

                // const SizedBox(width: 4),

                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Go to last page',
                  onPressed: currentPage == totalPages
                      ? null
                      : () {
                    if (isLoading) return;
                    onLast();
                  },
                  icon: const Icon(
                    Icons.keyboard_double_arrow_right_rounded,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}