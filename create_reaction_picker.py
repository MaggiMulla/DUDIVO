import os

widget_dir = 'lib/core/widgets'
os.makedirs(widget_dir, exist_ok=True)
widget_path = os.path.join(widget_dir, 'dudivo_reaction_picker.dart')

code = """import 'package:flutter/material.dart';

class DudivoReactionPicker extends StatelessWidget {
  final Function(String) onReact;
  
  const DudivoReactionPicker({super.key, required this.onReact});

  void _showFullPicker(BuildContext context) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add Reaction'),
        content: TextField(
          controller: controller,
          maxLength: 2,
          decoration: const InputDecoration(hintText: 'Type any emoji here'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (controller.text.trim().isNotEmpty) {
                onReact(controller.text.trim());
                Navigator.pop(context);
              }
            },
            child: const Text('React'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final defaultEmojis = ['❤️', '😂', '😮', '😢', '🙏', '🔥'];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ...defaultEmojis.map((emoji) => InkWell(
            onTap: () => onReact(emoji),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(emoji, style: const TextStyle(fontSize: 22)),
            ),
          )),
          Container(width: 1, height: 24, color: Colors.grey.withOpacity(0.3), margin: const EdgeInsets.symmetric(horizontal: 6)),
          IconButton(
            icon: const Icon(Icons.add_reaction_outlined),
            onPressed: () => _showFullPicker(context),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ],
      ),
    );
  }
}
"""

with open(widget_path, 'w') as f:
    f.write(code)

print("✅ DudivoReactionPicker widget created successfully!")
