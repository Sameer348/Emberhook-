import 'package:flutter/material.dart';

import '../audio.dart';
import '../render/art.dart';
import '../store.dart';

const ink = Color(0xFF120A18), panel = Color(0xF21C1226), line = Color(0xFF5A3A4A);
const cream = Color(0xFFFFF0D8), gold = Color(0xFFFFB85C), dim = Color(0xFFCDB9B4), violet = Color(0xFFB18CFF);

/// What every screen needs.
class App {
  App(this.store, this.audio, this.art);
  final Store store;
  final Audio audio;
  final Art art;
}

TextStyle type(double size, {Color color = cream, bool bold = false, double space = .4}) =>
    TextStyle(fontFamily: 'Oswald', fontSize: size, color: color, fontWeight: bold ? FontWeight.w600 : FontWeight.w500, letterSpacing: space, height: 1.35, decoration: TextDecoration.none);

/// Quick fade between screens.
Route<T> fadeTo<T>(Widget w, {bool see = false}) => PageRouteBuilder(
      opaque: !see,
      barrierColor: see ? const Color(0xAA0A0510) : null,
      transitionDuration: const Duration(milliseconds: 180),
      reverseTransitionDuration: const Duration(milliseconds: 120),
      pageBuilder: (_, _, _) => w,
      transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: CurveTween(curve: Curves.easeOut).animate(a), child: child),
    );

class MenuButton extends StatefulWidget {
  const MenuButton(this.label, this.onTap, {super.key, this.main = false, this.width = 220, this.note});
  final String label;
  final String? note;
  final VoidCallback? onTap;
  final bool main;
  final double width;

  @override
  State<MenuButton> createState() => _MenuButtonState();
}

class _MenuButtonState extends State<MenuButton> {
  bool _down = false, _focus = false;

  @override
  Widget build(BuildContext context) {
    final main = widget.main;
    return Semantics(
      button: true,
      enabled: widget.onTap != null,
      label: widget.note == null ? widget.label : '${widget.label}. ${widget.note}',
      excludeSemantics: true,
      onTap: widget.onTap,
      child: FocusableActionDetector(
        onShowFocusHighlight: (v) => setState(() => _focus = v),
        actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => widget.onTap?.call())},
        child: GestureDetector(
          onTapDown: (_) => setState(() => _down = true),
          onTapUp: (_) => setState(() => _down = false),
          onTapCancel: () => setState(() => _down = false),
          onTap: widget.onTap,
          child: AnimatedScale(
            scale: _down ? .97 : 1,
            duration: const Duration(milliseconds: 110),
            curve: Curves.easeOut,
            child: Container(
              width: widget.width,
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
              margin: const EdgeInsets.symmetric(vertical: 4),
              decoration: BoxDecoration(
                color: main ? (_down ? const Color(0xFFE89A3C) : gold) : (_down ? const Color(0xFF3A2438) : const Color(0xE6281A34)),
                border: Border.all(color: _focus ? cream : (main ? const Color(0xFFFFE3AE) : line), width: 2),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(widget.label, textAlign: TextAlign.center, style: type(17, bold: true, color: main ? ink : cream)),
                  if (widget.note != null) Text(widget.note!, textAlign: TextAlign.center, style: type(13, color: main ? ink : dim)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A titled page with a back button, used by settings and legal text.
class Sheet extends StatelessWidget {
  const Sheet({super.key, required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
        color: panel,
        child: SafeArea(
          child: Column(children: [
            Row(children: [
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, color: cream), tooltip: 'Back'),
              const SizedBox(width: 4),
              Text(title, style: type(22, bold: true)),
            ]),
            Container(height: 2, color: line),
            Expanded(child: child),
          ]),
        ),
      );
}
