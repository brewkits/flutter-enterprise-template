extension StringToNumberExtension on String {
  int get toInt => int.parse(this);
  int? get toIntOrNull => int.tryParse(this);
  double get toDouble => double.parse(this);
  double? get toDoubleOrNull => double.tryParse(this);
}
