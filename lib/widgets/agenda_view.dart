import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:class_manager/models/agenda_event.dart';
import 'package:class_manager/state/app_state.dart';
import 'package:class_manager/theme/palette.dart';
import 'package:class_manager/widgets/glass.dart';

class HomeViewSelector extends StatelessWidget {
  const HomeViewSelector({super.key});

  Future<void> _open(BuildContext context) async {
    final state = context.read<AppState>();
    final anchor = context.findRenderObject()! as RenderBox;
    final navigator = Navigator.of(context);
    final overlay = navigator.overlay!.context.findRenderObject()! as RenderBox;
    final origin = anchor.localToGlobal(Offset.zero, ancestor: overlay);
    final route = _HomeViewMenuRoute(
      anchor: origin & anchor.size,
      selected: state.settings.homeViewMode,
      color: themeColorOf(state.settings),
      liquid: state.settings.liquidGlass,
      jelly: state.settings.jellyEffect,
      reduceMotion: MediaQuery.disableAnimationsOf(context),
    );
    final mode = await navigator.push<HomeViewMode>(route);
    // Preserve the scene being sampled until the glass has folded away.
    await route.completed;
    if (mode == null || !context.mounted) return;
    try {
      await state.setHomeViewMode(mode);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('视图切换失败，请重试')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Semantics(
      button: true,
      label: '切换视图，当前${state.settings.homeViewMode.label}',
      child: SizedBox(
        key: const ValueKey('home_view_selector'),
        width: 104,
        height: 34,
        child: LiquidGlass(
          onTap: () => _open(context),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          radius: BorderRadius.circular(12),
          tintAlphaOverride: 0.22,
          child: SizedBox.expand(
            child: Row(
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      state.settings.homeViewMode.shortLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.expand_more_rounded,
                  color: Colors.white70,
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Animate the panel's visible height, never an Opacity/Transform layer around
/// its backdrop filters. Opacity's offscreen buffer loses the live scene until
/// opacity reaches 1, producing a transparent menu followed by a material pop.
class _HomeViewMenuRoute extends PopupRoute<HomeViewMode> {
  _HomeViewMenuRoute({
    required this.anchor,
    required this.selected,
    required this.color,
    required this.liquid,
    required this.jelly,
    required this.reduceMotion,
  });

  final Rect anchor;
  final HomeViewMode selected;
  final Color color;
  final bool liquid;
  final bool jelly;
  final bool reduceMotion;
  static const _height = 156.0;
  double? _closingFrom;
  double _closingHeight = 0;

  @override
  Color get barrierColor => Colors.transparent;
  @override
  bool get barrierDismissible => true;
  @override
  String get barrierLabel => '关闭视图菜单';
  @override
  Duration get transitionDuration =>
      reduceMotion ? Duration.zero : Duration(milliseconds: liquid ? 300 : 180);
  @override
  Duration get reverseTransitionDuration =>
      reduceMotion ? Duration.zero : const Duration(milliseconds: 180);

  Curve get _revealCurve => liquid && jelly && !reduceMotion
      ? const Cubic(0.2, 0.85, 0.25, 1.06)
      : Curves.easeOutCubic;

  @override
  bool didPop(HomeViewMode? result) {
    final motion = controller;
    _closingFrom = motion?.value;
    _closingHeight = _revealCurve.transform(motion?.value ?? 0);
    if (!reduceMotion && motion != null && motion.value > 0) {
      // Base an early reversal's duration on visible height, rather than the
      // nonlinear controller time, to avoid an abrupt disappearance on retap.
      final visible = _revealCurve.transform(motion.value).clamp(0.0, 1.0);
      motion.reverseDuration = Duration(
        microseconds:
            (reverseTransitionDuration.inMicroseconds * visible / motion.value)
                .round(),
      );
    }
    return super.didPop(result);
  }

  double _visibleProgress(double value) {
    final start = _closingFrom;
    if (start == null || start <= 0) return _revealCurve.transform(value);
    // Rebase at the current pose before reversing. Closing can use a quicker
    // symmetric curve without jumping or replaying the opening's settle tail.
    return _closingHeight *
        Curves.easeInOutCubic.transform((value / start).clamp(0.0, 1.0));
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - 24).clamp(0.0, 200.0);
        final right = (constraints.maxWidth - anchor.right).clamp(
          12.0,
          constraints.maxWidth - width - 12,
        );
        final top = (anchor.bottom + 6).clamp(
          12.0,
          (constraints.maxHeight - _height - 12).clamp(12.0, double.infinity),
        );
        return AnimatedBuilder(
          animation: animation,
          builder: (context, child) {
            final reveal = _visibleProgress(animation.value);
            return Stack(
              children: [
                Positioned(
                  top: top,
                  right: right,
                  width: width,
                  child: Material(
                    type: MaterialType.transparency,
                    child: LiquidGlass(
                      key: const ValueKey('home_view_menu_glass'),
                      nativeBackdrop: true,
                      showShadow: false,
                      // Native blur and Lens reflection stay stable while the
                      // bounds change; magnifier layers can retain old bounds.
                      backgroundColor: Color(liquid ? 0x66121A22 : 0xCC121A22),
                      tintAlphaOverride: 0.24,
                      radius: BorderRadius.circular(20),
                      padding: EdgeInsets.zero,
                      child: SizedBox(
                        key: const ValueKey('home_view_menu_reveal'),
                        height: _height * reveal,
                        // Keep row geometry and blur strength unchanged as the
                        // rounded glass edge reveals/hides the rows from the top.
                        child: ClipRect(
                          child: OverflowBox(
                            alignment: Alignment.topCenter,
                            minHeight: _height,
                            maxHeight: _height,
                            minWidth: width,
                            maxWidth: width,
                            child: child,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Column(
              children: [
                for (final item in HomeViewMode.values)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: SizedBox(
                      height: 44,
                      child: LiquidGlass(
                        key: ValueKey('home_mode_${item.name}'),
                        nativeBackdrop: true,
                        showShadow: false,
                        radius: BorderRadius.circular(14),
                        tintColor: color,
                        tintAlphaOverride: item == selected ? 0.7 : 0.04,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        onTap: () => Navigator.of(context).pop(item),
                        child: SizedBox.expand(
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  item.shortLabel,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              if (item == selected)
                                Icon(
                                  Icons.check_rounded,
                                  color: color,
                                  size: 18,
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => child;
}
