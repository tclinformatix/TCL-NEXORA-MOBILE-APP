import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:flutter/material.dart';

class SearchFilterDropdown extends StatelessWidget{
  final String label;
  final IconData icon;
  final double width;
  final String defaultValue;
  final List<String>? values;
  final void Function(String?) onChanged;

  const SearchFilterDropdown({
    super.key,
    required this.label,
    required this.icon,
    this.width = double.infinity,
    required this.defaultValue,
    this.values,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(label, style: Theme.of(context).textTheme.labelLarge,),
          ),
          DropdownButtonFormField2<String>(
            isExpanded: true,
            style: Theme.of(context).textTheme.bodySmall,
            value: defaultValue,
            items: [
              DropdownMenuItem(value: defaultValue, child: Text(defaultValue)),
              if(values != null && values!.isNotEmpty)...[
                for(String value in values!)...[
                  DropdownMenuItem(value: value, child: Text(value)),
                ]
              ]
            ],
            onChanged: onChanged,
            decoration: InputDecoration(
              visualDensity: VisualDensity.compact,
              contentPadding: EdgeInsets.zero,
              prefixIcon: Icon(icon),
            ),
          ),
        ],
      ),
    );
  }
}