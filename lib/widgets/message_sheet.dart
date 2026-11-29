import 'package:flutter/material.dart';
import '../services/share_service.dart';

/// Bottom sheet that previews a message, lets the user tweak it, then copy /
/// open WhatsApp / use the system share sheet. [variants] are (label, text).
Future<void> showMessageSheet(
  BuildContext context, {
  required String title,
  required List<(String, String)> variants,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _MessageSheet(title: title, variants: variants),
  );
}

class _MessageSheet extends StatefulWidget {
  final String title;
  final List<(String, String)> variants;
  const _MessageSheet({required this.title, required this.variants});
  @override
  State<_MessageSheet> createState() => _MessageSheetState();
}

class _MessageSheetState extends State<_MessageSheet> {
  int _i = 0;
  late final TextEditingController _c = TextEditingController(text: widget.variants.first.$2);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _pick(int i) => setState(() {
        _i = i;
        _c.text = widget.variants[i].$2;
      });

  Future<void> _whatsApp() async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await ShareService.whatsApp(_c.text);
    if (!ok) {
      await ShareService.copy(_c.text);
      messenger.showSnackBar(const SnackBar(content: Text('WhatsApp not available — message copied instead')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            if (widget.variants.length > 1) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var i = 0; i < widget.variants.length; i++)
                    ChoiceChip(
                      label: Text(widget.variants[i].$1),
                      selected: _i == i,
                      onSelected: (_) => _pick(i),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            TextField(controller: _c, minLines: 6, maxLines: 14, style: const TextStyle(fontSize: 14)),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.copy, size: 18),
                    label: const Text('Copy'),
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      await ShareService.copy(_c.text);
                      messenger.showSnackBar(const SnackBar(content: Text('Copied')));
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.ios_share, size: 18),
                    label: const Text('Share'),
                    onPressed: () => ShareService.shareText(_c.text),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFF25D366), foregroundColor: Colors.white),
                icon: const Icon(Icons.send, size: 18),
                label: const Text('Send via WhatsApp'),
                onPressed: _whatsApp,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
