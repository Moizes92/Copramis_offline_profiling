import 'package:material_ui/material_ui.dart';

import '../../../../core/themes/app_colors.dart';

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
  const StockContextMenu({
    super.key,
    required this.actions,
    this.triggerBuilder,
  });

  final List<StockMenuAction> actions;
  final Widget Function(
    BuildContext context,
    VoidCallback openMenu,
    Widget trigger,
  )?
  triggerBuilder;

  @override
  State<StockContextMenu> createState() => _StockContextMenuState();
}

class _StockContextMenuState extends State<StockContextMenu>
    with SingleTickerProviderStateMixin {
  final _portal = OverlayPortalController();
  final _link = LayerLink();
  final _menuKey = GlobalKey();
  final _triggerKey = GlobalKey();
  late final AnimationController _controller;
  late final CurvedAnimation _scale;
  double _menuWidth = 176;
  double _menuHeight = 88;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _scale = CurvedAnimation(parent: _controller, curve: Curves.easeOutBack);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _open() {
    _menuHeight =
        widget.actions.length * 44.0 + (widget.actions.length - 1) * .5;
    _portal.show();
    _controller.forward(from: 0);
  }

  void _close() {
    if (!_portal.isShowing) return;
    _controller.reverse().whenComplete(() {
      if (mounted) _portal.hide();
    });
  }

  @override
  Widget build(BuildContext context) => OverlayPortal(
    controller: _portal,
    overlayChildBuilder: (_) => _overlay(context),
    child:
        widget.triggerBuilder?.call(context, _open, _trigger()) ?? _trigger(),
  );

  Widget _trigger() => CompositedTransformTarget(
    key: _triggerKey,
    link: _link,
    child: InkWell(
      onTap: _open,
      borderRadius: BorderRadius.circular(20),
      child: const Padding(
        padding: EdgeInsets.only(left: 4),
        child: Icon(Icons.more_vert, size: 20, color: AppColors.textSecondary),
      ),
    ),
  );

  Widget _overlay(BuildContext context) {
    final box = _triggerKey.currentContext!.findRenderObject()! as RenderBox;
    final origin = box.localToGlobal(Offset.zero);
    final screen = MediaQuery.sizeOf(context);
    final alignStart = origin.dx + _menuWidth < screen.width;
    final below = origin.dy + box.size.height + 4;
    final desiredTop = below + _menuHeight < screen.height
        ? below
        : origin.dy - _menuHeight - 4;
    final maxTop = (screen.height - _menuHeight - 8).clamp(8.0, screen.height);
    final menuTop = desiredTop.clamp(8.0, maxTop);
    final offset = Offset(alignStart ? 0 : box.size.width, menuTop - origin.dy);
    final anchor = alignStart ? Alignment.topLeft : Alignment.topRight;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: _close,
      child: Stack(
        children: [
          CompositedTransformFollower(
            link: _link,
            offset: offset,
            followerAnchor: anchor,
            showWhenUnlinked: false,
            child: ScaleTransition(
              alignment: anchor,
              scale: _scale,
              child: _measure(
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: .15),
                        blurRadius: 16,
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: _items(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _measure(Widget child) => IntrinsicWidth(
    key: _menuKey,
    child: IntrinsicHeight(child: child),
  );

  List<Widget> _items() {
    final items = <Widget>[];
    for (var index = 0; index < widget.actions.length; index++) {
      items.add(_item(widget.actions[index]));
      if (index < widget.actions.length - 1) {
        items.add(
          const Divider(height: .5, thickness: .5, color: AppColors.border),
        );
      }
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final box = _menuKey.currentContext?.findRenderObject() as RenderBox?;
      if (box != null) {
        _menuWidth = box.size.width;
        _menuHeight = box.size.height;
      }
    });
    return items;
  }

  Widget _item(StockMenuAction action) {
    final color = action.destructive
        ? AppColors.destructive
        : AppColors.textPrimary;
    return InkWell(
      onTap: () {
        _close();
        action.onTap();
      },
      child: SizedBox(
        height: 44,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                action.label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: color,
                ),
              ),
              const SizedBox(width: 24),
              Icon(
                action.icon,
                size: 18,
                color: action.destructive ? color : AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
