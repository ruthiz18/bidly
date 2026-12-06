import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/order.dart';
import '../repositories/order_repository.dart';
import '../state/auth_state.dart';
import '../widgets/auth_widgets.dart' show AuthColors;
import '../widgets/brand_ui.dart';
import '../widgets/empty_view.dart';
import '../widgets/error_view.dart';
import '../widgets/loading_view.dart';

/// Private chat between the buyer and seller of one sale.
class OrderChatScreen extends StatefulWidget {
  const OrderChatScreen({
    super.key,
    required this.itemId,
    required this.otherName,
  });

  final String itemId;
  final String otherName;

  @override
  State<OrderChatScreen> createState() => _OrderChatScreenState();
}

class _OrderChatScreenState extends State<OrderChatScreen> {
  final _text = TextEditingController();
  late final Stream<List<OrderMessage>> _messages;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _messages = context.read<OrderRepository>().watchMessages(widget.itemId);
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final msg = _text.text.trim();
    final uid = context.read<AuthState>().uid;
    if (msg.isEmpty || uid == null || _sending) return;
    setState(() => _sending = true);
    try {
      await context.read<OrderRepository>().sendMessage(widget.itemId, uid, msg);
      _text.clear();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Message not sent. Try again.')));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = context.watch<AuthState>().uid;
    return Scaffold(
      backgroundColor: AuthColors.page,
      appBar: BrandAppBar(title: 'Chat · ${widget.otherName}', centered: true),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<List<OrderMessage>>(
              stream: _messages,
              builder: (context, snap) {
                if (snap.hasError) {
                  return const ErrorView(message: 'Could not load messages.');
                }
                if (!snap.hasData) return const LoadingView();
                final list = snap.data!;
                if (list.isEmpty) {
                  return const EmptyView(
                    icon: Icons.chat_bubble_outline,
                    message:
                        'No messages yet.\nAgree on delivery or pickup here.',
                  );
                }
                return ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(16),
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final m = list[list.length - 1 - i];
                    final mine = m.senderId == uid;
                    return Align(
                      alignment:
                          mine ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        constraints: BoxConstraints(
                            maxWidth: MediaQuery.of(context).size.width * 0.72),
                        decoration: BoxDecoration(
                          color: mine ? AuthColors.navy : Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: mine
                              ? null
                              : Border.all(color: AuthColors.border),
                        ),
                        child: Text(m.text,
                            style: TextStyle(
                                fontSize: 15.5,
                                height: 1.3,
                                color: mine ? Colors.white : AuthColors.ink)),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _text,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 1000,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        hintText: 'Write a message',
                        counterText: '',
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: const BorderSide(color: AuthColors.border),
                        ),
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _sending ? null : _send,
                    style: IconButton.styleFrom(
                        backgroundColor: AuthColors.navy),
                    icon: const Icon(Icons.send, color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
