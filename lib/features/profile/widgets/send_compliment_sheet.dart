import 'package:flutter/material.dart';

class SendComplimentSheet extends StatefulWidget {
  final String recipientName;
  final Future<bool> Function(String message) onSend;

  const SendComplimentSheet({
    super.key,
    required this.recipientName,
    required this.onSend,
  });

  @override
  State<SendComplimentSheet> createState() =>
      _SendComplimentSheetState();
}

class _SendComplimentSheetState
    extends State<SendComplimentSheet> {
  final TextEditingController _controller =
      TextEditingController();

  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final message = _controller.text.trim();

    if (message.isEmpty || _sending) {
      return;
    }

    setState(() {
      _sending = true;
    });

    final success = await widget.onSend(message);

    if (!mounted) {
      return;
    }

    setState(() {
      _sending = false;
    });

    if (success) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context)
                .viewInsets
                .bottom +
            20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Send a compliment',
            style: Theme.of(context)
                .textTheme
                .titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            'Say something kind to ${widget.recipientName}.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            autofocus: true,
            minLines: 3,
            maxLines: 5,
            maxLength: 280,
            decoration: const InputDecoration(
              hintText: 'Write a genuine compliment...',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _sending ? null : _send,
              icon: _sending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.favorite),
              label: Text(
                _sending ? 'Sending...' : 'Send compliment',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
