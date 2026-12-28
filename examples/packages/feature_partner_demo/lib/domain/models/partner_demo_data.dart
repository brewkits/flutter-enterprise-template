class PartnerDemoData {
  const PartnerDemoData({
    required this.title,
    required this.completed,
    required this.elapsedMs,
    required this.statusCode,
  });

  final String title;
  final bool completed;

  /// Round-trip duration of the HTTP call, measured by the data source.
  final int elapsedMs;
  final int statusCode;
}
