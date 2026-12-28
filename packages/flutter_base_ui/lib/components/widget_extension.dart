import 'package:flutter/material.dart';

extension ExtWidget on Widget {
  Widget get expanded => Expanded(child: this);
  Widget get flexible => Flexible(child: this);
}
