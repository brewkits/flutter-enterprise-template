import 'package:flutter/material.dart';

class RefreshIndicatorStyle1 extends StatelessWidget {
  const RefreshIndicatorStyle1({
    required this.child,
    required this.onRefresh,
    super.key,
  });
  final Widget child;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      // color: Colors.white,
      // backgroundColor: Colors.blue,
      // strokeWidth: 3.0,
      // displacement: 40.0,
      // edgeOffset: 0.0,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: child,
      ),
    );
  }
}
