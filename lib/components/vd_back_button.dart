import 'package:flutter/material.dart';

/// The back step on the coloured teacher headers. The same 20 px arrow sits
/// where it always was, inside a 44 × 44 target that screen readers call
/// "Quay lại" (the bare icon was about 20 × 24 px and unnamed).
class VdBackButton extends StatelessWidget {
  final Color color;
  const VdBackButton({super.key, required this.color});

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Quay lại',
    excludeSemantics: true,
    child: InkResponse(
      onTap: () => Navigator.maybePop(context),
      radius: 24,
      child: SizedBox(
        width: 44,
        height: 44,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Icon(Icons.arrow_back_ios, color: color, size: 20),
        ),
      ),
    ),
  );
}
