import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/factory_provider.dart';

class VoiceAssistantSheet extends StatefulWidget {
  const VoiceAssistantSheet({super.key});

  @override
  State<VoiceAssistantSheet> createState() => _VoiceAssistantSheetState();
}

class _VoiceAssistantSheetState extends State<VoiceAssistantSheet> {
  final _manualTextCtrl = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<FactoryProvider>();

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 5,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'المساعد الصوتي "فاكتوري"',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              provider.lastAssistantReply,
              style: const TextStyle(fontSize: 14, height: 1.5),
            ),
          ),
          if (provider.lastTranscript.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'سمعتك بتقول: "${provider.lastTranscript}"',
              style: const TextStyle(color: Colors.black54, fontSize: 13),
            ),
          ],
          const SizedBox(height: 18),
          GestureDetector(
            onTap: provider.toggleVoiceListening,
            child: CircleAvatar(
              radius: 38,
              backgroundColor: provider.isListening
                  ? const Color(0xFFDC2626)
                  : const Color(0xFF10B981),
              child: Icon(
                provider.isListening ? Icons.stop : Icons.mic,
                color: Colors.white,
                size: 36,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            provider.isListening
                ? 'جاري الاستماع بالعامية المصرية...'
                : 'اضغط للتحدث أو اكتب الأمر بالأسفل',
            style: const TextStyle(fontSize: 12, color: Colors.black54),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _manualTextCtrl,
                  decoration: const InputDecoration(
                    hintText:
                        'مثال: العميل أحمد عامل فاتورة بـ 20 ألف كل 5 أيام',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                icon: const Icon(Icons.send),
                onPressed: () {
                  final txt = _manualTextCtrl.text.trim();
                  if (txt.isNotEmpty) {
                    provider.processVoiceText(txt);
                    _manualTextCtrl.clear();
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}
