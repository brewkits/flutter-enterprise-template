class AppSetting {
  AppSetting({
    this.cloudFrontUrl = '',
    this.numberFileAttach = 0,
    this.totalFileLengthAttach = 0,
  });

  /// Reads the server's key/value list. A key it leaves out, or sends in a
  /// form that cannot be read, keeps its value from [defaults] (the build's
  /// configuration); without [defaults], the empty value. A missing key used
  /// to become 0 even with configured values at hand, and "attach at most
  /// 0 files" blocked every attachment.
  factory AppSetting.fromListFields(List<dynamic> json, {AppSetting? defaults}) {
    String? cloudFrontUrl;
    int? numberFileAttach;
    double? totalFileLengthAttach;

    for (final element in json) {
      if (element is Map<String, dynamic>) {
        final key = element['key'];
        final value = element['value'];
        switch (key) {
          case 'cloud_front_url':
            cloudFrontUrl = value?.toString();
          case 'number_file_attach':
            if (value != null) {
              numberFileAttach = int.tryParse(value.toString());
            }
          case 'total_file_length_attach':
            if (value != null) {
              totalFileLengthAttach = double.tryParse(value.toString());
            }
        }
      }
    }

    return AppSetting(
      cloudFrontUrl: cloudFrontUrl ?? defaults?.cloudFrontUrl ?? '',
      numberFileAttach: numberFileAttach ?? defaults?.numberFileAttach ?? 0,
      totalFileLengthAttach:
          totalFileLengthAttach ?? defaults?.totalFileLengthAttach ?? 0,
    );
  }

  factory AppSetting.fromJson(Map<String, dynamic> map) {
    return AppSetting(
      cloudFrontUrl: map['cloudFrontUrl'] as String,
      numberFileAttach: map['numberFileAttach'] as int,
      totalFileLengthAttach: (map['totalFileLengthAttach'] as num).toDouble(),
    );
  }
  String cloudFrontUrl;
  int numberFileAttach;
  double totalFileLengthAttach;

  Map<String, dynamic> toJson() {
    return {
      'cloudFrontUrl': cloudFrontUrl,
      'numberFileAttach': numberFileAttach,
      'totalFileLengthAttach': totalFileLengthAttach,
    };
  }
}
