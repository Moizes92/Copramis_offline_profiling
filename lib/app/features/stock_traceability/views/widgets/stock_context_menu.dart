import 'package:flutter/material.dart';

import '../../../../core/themes/app_theme.dart';

class StockMenuAction {
  const StockMenuAction({
    required this.label,
    required this.icon,
    required this.onTap,
    this.destructive = false,
  });
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool destructive;
}

class StockContextMenu extends StatefulWidget {
  const StockContextMenu({super.key, required this.actions});
  final List<StockMenuAction> actions;

  @override
  State<StockContextMenu> createState() => _StockContextMenuState();
}

class _StockContextMenuState extends State<StockContextMenu>
    with SingleTickerProviderStateMixin {
  final _portal = OverlayPortalController();
  final _link = LayerLink();
  late final AnimationController _controller;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 490),
    );
    _scale = CurvedAnimation(parent: _controller, curve: Curves.easeOutBack);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _open() {
    _portal.show();
    _controller.forward(from: 0);
  }

  void _close() => _controller.reverse().whenComplete(_portal.hide);

  @override
  Widget build(BuildContext context) => OverlayPortal(
    controller: _portal,
    overlayChildBuilder: (_) => GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: _close,
      child: CompositedTransformFollower(
        link: _link,
        targetAnchor: Alignment.bottomRight,
        followerAnchor: Alignment.topRight,
        offset: const Offset(0, 4),
        child: ScaleTransition(
          scale: _scale,
          alignment: Alignment.topRight,
          child: Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            elevation: 10,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: widget.actions.map(_item).toList(),
            ),
          ),
        ),
      ),
    ),
    child: CompositedTransformTarget(
      link: _link,
      child: InkWell(
        onTap: _open,
        borderRadius: BorderRadius.circular(20),
        child: const Padding(
          padding: EdgeInsets.all(5),
          child: Icon(Icons.more_vert, color: AppTheme.textSecondary),
        ),
      ),
    ),
  );

  Widget _item(StockMenuAction action) => InkWell(
    onTap: () {
      _close();
      action.onTap();
    },
    child: SizedBox(
      height: 44,
      width: 176,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              action.label,
              style: TextStyle(color: action.destructive ? Colors.red : null),
            ),
            Icon(
              action.icon,
              size: 18,
              color: action.destructive ? Colors.red : null,
            ),
          ],
        ),
      ),
    ),
  );
}
