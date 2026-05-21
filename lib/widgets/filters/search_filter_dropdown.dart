import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:flutter/material.dart';
import 'package:nexora/widgets/forms/custom_text_form_field.dart';
import 'package:nexora/widgets/loaders/skeleton/filters_list_skeleton_loader.dart';

import '../../theme/app_theme.dart';

class SearchFilterDropdown extends StatelessWidget{
  final String label;
  final IconData? icon;
  final double width;
  final String defaultValue;
  final String? selectedValue;
  final TextEditingController? searchController;
  final String? searchHint;
  final bool enabled;
  final String? disabledHint;
  final bool isLoading;
  final bool isDense;
  final bool? isRequired;
  final List<String>? values;
  final void Function(String?) onChanged;
  final String? Function(String?)? validator;
  final String? errorText;
  final AutovalidateMode? autoValidateMode;

  const SearchFilterDropdown({
    super.key,
    required this.label,
    this.icon,
    this.width = double.infinity,
    required this.defaultValue,
    this.selectedValue,
    this.searchController,
    this.searchHint,
    this.enabled = true,
    this.disabledHint,
    this.isLoading = false,
    this.isDense = false,
    this.isRequired = false,
    this.values,
    required this.onChanged,
    this.validator,
    this.errorText,
    this.autoValidateMode,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: RichText(
                    text: TextSpan(
                      text: label,
                      style: Theme.of(context).textTheme.labelLarge,
                      children: [
                        TextSpan(
                          text: isRequired == true ? " *" : "",
                          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: AppTheme.dangerColor,
                          )
                        )
                      ],
                    ),
                  ),
                ),
              ),

              if(!isLoading && enabled && selectedValue != null && selectedValue != defaultValue)...[
                const SizedBox(width: 8,),
                TextButton(
                  onPressed: () {
                    onChanged(null);
                  },
                  child: const Text('Clear'),
                )
              ]
            ],
          ),
          if (isLoading)...[
            const FilterSkeletonContainer(),
          ]
          else...[
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField2<String>(
                    dropdownSearchData: searchController != null ? DropdownSearchData(
                      searchController: searchController!,
                      searchInnerWidget: Padding(
                        padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                        child: CustomTextFormField(
                          controller: searchController!,
                          hint: searchHint ?? 'Search',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffix: searchController!.text.isNotEmpty ? IconButton(
                            onPressed: () => searchController!.clear(),
                            icon: const Icon(Icons.close_rounded),
                          ) : null,
                          maxLines: 1,
                        ),
                      ),
                      searchInnerWidgetHeight: 50,
                    ) : null,
                    autovalidateMode: autoValidateMode ?? AutovalidateMode.disabled,
                    dropdownStyleData: const DropdownStyleData(maxHeight: 300),
                    isExpanded: true,
                    style: Theme.of(context).textTheme.bodySmall,
                    value: selectedValue ?? defaultValue,
                    menuItemStyleData: MenuItemStyleData(
                      selectedMenuItemBuilder: (context, item) => Container(
                        color: AppTheme.primaryColor.withAlpha(50),
                        child: item,
                      )
                    ),
                    selectedItemBuilder: ((context) {
                      return [
                        if(values == null || !values!.contains(defaultValue)) defaultValue,
                        ...(values ?? []),
                      ].map<Widget>((item) {
                        return Text(item, style: Theme.of(context).textTheme.bodySmall?.copyWith(overflow: TextOverflow.ellipsis),);
                      }).toList();
                    }),
                    items: [
                      if(values == null || !values!.contains(defaultValue)) DropdownMenuItem(value: defaultValue, child: Text(defaultValue)),
                      if(values != null && values!.isNotEmpty)...[
                        for(String value in values!)...[
                          DropdownMenuItem(value: value, child: Text(value)),
                        ]
                      ]
                    ],
                    onChanged: enabled ? onChanged : null,
                    validator: errorText != null ? null : validator,
                    decoration: InputDecoration(
                      enabled: enabled,
                      isDense: isDense,
                      visualDensity: isDense ? VisualDensity.compact : null,
                      contentPadding: !isDense ? EdgeInsets.zero : const EdgeInsets.fromLTRB(0, 10, 6, 10),
                      prefixIcon: icon != null ? Icon(icon) : null,
                      // error: errorText != null ? Padding(
                      //   padding: const EdgeInsets.only(left: 12),
                      //   child: Text(
                      //     errorText!,
                      //     style: Theme.of(context).textTheme.labelLarge?.apply(
                      //       color: AppTheme.dangerColor,
                      //     ),
                      //   ),
                      // ) : null,
                      errorText: errorText,
                      errorMaxLines: 10,
                      errorStyle: Theme.of(context).textTheme.labelLarge?.apply(
                        color: AppTheme.dangerColor,
                      ),
                    ),
                  ),
                ),

                // if(enabled && selectedValue != null)...[
                //   IconButton(
                //     onPressed: () {
                //       onChanged(null);
                //     },
                //     icon: const Icon(Icons.clear),
                //     tooltip: 'Clear Filter',
                //   )
                // ]
              ],
            ),
          ],


          if (!enabled && disabledHint != null)...[
            Align(
              alignment: AlignmentGeometry.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  disabledHint!,
                  style: Theme.of(context).textTheme.bodySmall
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}