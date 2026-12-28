/// Widget types recognized by the SDUI renderer in [SduiWidgetFactory].
enum SduiWidgetType {
  // Layout
  text,
  banner,
  button,
  column,
  row,
  scroll,
  padding,
  container,
  sizedBox,
  divider,
  // Unknown — fallback
  unknown;

  static SduiWidgetType fromString(String? value) => switch (value) {
    'text' => text,
    'banner' => banner,
    'button' => button,
    'column' => column,
    'row' => row,
    'scroll' => scroll,
    'padding' => padding,
    'container' => container,
    'sized_box' => sizedBox,
    'divider' => divider,
    _ => unknown,
  };
}
