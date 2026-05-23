extension StringTransformations on String {
  String capitalize() {
    if (isEmpty) return this;
    return "${this[0].toUpperCase()}${substring(1).toLowerCase()}";
  }

  String capitalizeEach() {
    if (isEmpty) return this;
    return split(" ").map((str) => str.capitalize()).join(" ");
  }

  String toTitleCase() {
    if (isEmpty) return this;
    return replaceAll(RegExp(' +'), ' ').split(' ').map((str) => str.capitalize()).join(' ');
  }

  String toCamelCase() {
    if (isEmpty) return this;
    List<String> words = replaceAll(RegExp(' +'), ' ').split(' ');
    for (int i = 0; i < words.length; i++) {
      if (i == 0) {
        words[i] = words[i].toLowerCase();
        continue;
      }
      words[i] = words[i].capitalize();
    }

    return words.join('');
  }
}