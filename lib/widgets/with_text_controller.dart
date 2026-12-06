import 'package:flutter/material.dart';

/// Owns the text controller of a dialog. A dialog keeps drawing while it
/// animates away, so disposing the controller as soon as showDialog returns
/// crashes; here it is disposed when the dialog is really gone.
class WithTextController extends StatefulWidget {
  const WithTextController({super.key, this.text, required this.builder});

  /// What the field starts with.
  final String? text;
  final Widget Function(BuildContext context, TextEditingController controller)
      builder;

  @override
  State<WithTextController> createState() => _WithTextControllerState();
}

class _WithTextControllerState extends State<WithTextController> {
  late final _controller = TextEditingController(text: widget.text);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _controller);
}
