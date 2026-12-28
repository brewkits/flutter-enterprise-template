import 'package:flutter/material.dart';

class {{feature_name.pascalCase()}}Page extends StatelessWidget {
  const {{feature_name.pascalCase()}}Page({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // TODO(team): move the title to the app's localizations.
      appBar: AppBar(title: const Text('{{feature_name.pascalCase()}}')),
      body: const Center(child: Text('{{feature_name.pascalCase()}}')),
    );
  }
}
