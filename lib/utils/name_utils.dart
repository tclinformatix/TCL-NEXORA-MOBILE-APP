/// Returns up to [maxCharacters] initials from the first and last words in a
/// person's name. Empty or whitespace-only names return an empty string.
String getInitials(String? name, {int maxCharacters = 2}) {
  if (name == null || maxCharacters <= 0) return '';

  final words = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .toList();
  if (words.isEmpty) return '';

  if (maxCharacters == 1 || words.length == 1) {
    return words.first.substring(0, 1).toUpperCase();
  }

  final initials =
      '${words.first.substring(0, 1)}${words.last.substring(0, 1)}';
  final characterCount = maxCharacters.clamp(1, 2).toInt();
  return initials.substring(0, characterCount).toUpperCase();
}
