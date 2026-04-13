import 'package:flutter/material.dart';

/// InheritedWidget that carries the tab-switch callback from [MainShell]
/// down to [LibraryScreen] without creating circular imports.
class ShellCallback extends InheritedWidget {
  final VoidCallback onOpenReader;

  const ShellCallback({
    super.key,
    required this.onOpenReader,
    required super.child,
  });

  static ShellCallback? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShellCallback>();

  @override
  bool updateShouldNotify(ShellCallback old) => false;
}
