import 'package:flutter/material.dart';

class CustomAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final bool leading;
  final Widget? titleContent;
  final List<Widget> actions;
  final VoidCallback? onMenuPressed;

  const CustomAppBar({
    super.key,
    required this.title,
    this.leading = false,
    this.titleContent,
    this.actions = const [],
    this.onMenuPressed,
  });

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title:
          titleContent ??
          Text(title, style: const TextStyle(color: Colors.white)),
      backgroundColor: Theme.of(context).colorScheme.primary,
      centerTitle: true,
      leading: leading
          ? Tooltip(
              message: 'Voltar',
              child: BackButton(color: Colors.white),
            )
          : onMenuPressed != null
          ? IconButton(
              tooltip: 'Abrir menu',
              onPressed: onMenuPressed,
              icon: const Icon(Icons.menu, color: Colors.white),
            )
          : null,
      actions: actions,
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}
