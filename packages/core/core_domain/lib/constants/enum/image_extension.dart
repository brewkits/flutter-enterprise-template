/// Supported image file extensions
enum ImageExtension {
  jpg('jpg'),
  jpeg('jpeg'),
  png('png');

  const ImageExtension(this.value);

  final String value;

  /// Check if a file extension is valid against a list of allowed extensions
  /// If [allowedExtensions] is null, checks against all values
  static bool isValid(
    String extension, {
    List<ImageExtension>? allowedExtensions,
  }) {
    final lowerExt = extension.toLowerCase();
    final extensionsToCheck = allowedExtensions ?? values;
    return extensionsToCheck.any((e) => e.value == lowerExt);
  }

  /// Get list of allowed extensions as strings
  /// If [allowedExtensions] is null, returns all extensions
  static List<String> getExtensionValues([
    List<ImageExtension>? allowedExtensions,
  ]) {
    final extensionsToUse = allowedExtensions ?? values;
    return extensionsToUse.map((e) => e.value).toList();
  }

  /// Get formatted string for error messages
  /// If [allowedExtensions] is null, formats all extensions
  static String getExtensionsString([
    List<ImageExtension>? allowedExtensions,
  ]) {
    final extensionsToUse = allowedExtensions ?? values;
    return extensionsToUse.map((e) => e.value.toUpperCase()).join(', ');
  }

  /// Default: All extensions
  static const List<ImageExtension> all = [jpg, jpeg, png];

  /// Common preset: Only JPEG formats
  static const List<ImageExtension> jpegOnly = [jpg, jpeg];

  /// Common preset: Only PNG format
  static const List<ImageExtension> pngOnly = [png];
}
