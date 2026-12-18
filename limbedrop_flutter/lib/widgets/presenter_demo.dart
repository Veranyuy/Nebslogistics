import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data.dart';
import '../theme.dart';
import 'common.dart';

/// Hidden presenter tools. Long press the brand mark on Home, or the
/// assistant name on the console, to open them.
Future<void> showPresenterDemoControls(BuildContext context) {
  final state = AppScope.of(context);
  return showDialog<void>(
    context: context,
    builder: (dialog) => _DemoDialog(
      title: 'Presenter Demo Controls',
      body: 'Hidden tools for partner demos.',
      children: [
        PrimaryButton(
          label: 'Simulate Incoming Order',
          height: 46,
          onTap: () async {
            Navigator.of(dialog).pop();
            final order = await state.simulateIncoming();
            if (order == null || !context.mounted) return;
            _offerConsole(context, state, order);
          },
        ),
        const SizedBox(height: 8),
        OutlineButton(
          label: 'Reset Demo State',
          height: 46,
          onTap: () {
            Navigator.of(dialog).pop();
            state.resetDemo();
          },
        ),
      ],
    ),
  );
}

/// After a simulated order, go straight to the console that shows it.
void _offerConsole(BuildContext context, AppState state, OrderModel order) {
  final onConsole = state.screen == AppScreen.rider;
  showDialog<void>(
    context: context,
    builder: (dialog) => _DemoDialog(
      title: 'New Task Ready',
      body: onConsole
          ? '${order.id} · ${order.kind.label} is now in your Tasks tab.'
          : '${order.id} · ${order.kind.label} is at the top of the Assistant Console.',
      children: [
        PrimaryButton(
          label: onConsole ? 'Show New Task' : 'Open Assistant Console',
          height: 46,
          onTap: () {
            Navigator.of(dialog).pop();
            state.openConsole();
          },
        ),
        const SizedBox(height: 8),
        OutlineButton(
          label: 'Stay Here',
          height: 46,
          onTap: () => Navigator.of(dialog).pop(),
        ),
      ],
    ),
  );
}

/// The small panel used by the presenter demo dialogs.
class _DemoDialog extends StatelessWidget {
  const _DemoDialog({
    required this.title,
    required this.body,
    required this.children,
  });

  final String title;
  final String body;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: kSurface,
    insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    title: Text(
      title,
      maxLines: 1,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w800,
        color: kInk,
      ),
    ),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          body,
          maxLines: 2,
          style: const TextStyle(fontSize: 11.5, color: kMuted, height: 1.4),
        ),
        const SizedBox(height: 14),
        ...children,
      ],
    ),
  );
}
