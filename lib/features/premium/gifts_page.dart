import 'package:flutter/material.dart';

import '../../core/data/app_repository.dart';
import '../../core/services/coin_service.dart';
import '../../core/services/gift_catalog_service.dart';
import '../../core/services/gift_service.dart';

class GiftsPage extends StatefulWidget {
  final String receiverId;

  const GiftsPage({super.key, required this.receiverId});

  @override
  State<GiftsPage> createState() => _GiftsPageState();
}

class _GiftsPageState extends State<GiftsPage> {
  bool _sending = false;

  Future<void> _send(GiftItem gift) async {
    if (_sending) {
      return;
    }

    if (widget.receiverId.trim().isEmpty) {
      _showMessage('This profile cannot receive gifts.');
      return;
    }

    if (AppRepository.currentUserId.trim() == widget.receiverId.trim()) {
      _showMessage('You cannot send a gift to yourself.');
      return;
    }

    if (!CoinService.spend(gift.coinCost)) {
      _showMessage('Not enough coins.');
      return;
    }

    setState(() {
      _sending = true;
    });

    try {
      final sent = await GiftService.send(
        senderId: AppRepository.currentUserId,
        receiverId: widget.receiverId,
        giftId: gift.id,
        giftName: gift.name,
        giftEmoji: gift.emoji,
        coinCost: gift.coinCost,
      );

      if (!sent) {
        CoinService.add(gift.coinCost);

        if (mounted) {
          _showMessage('Could not send this gift. Your coins were returned.');
        }

        return;
      }

      if (!mounted) {
        return;
      }

      setState(() {});

      _showMessage(
        '${gift.emoji} ${gift.name} sent for ${gift.coinCost} coins.',
      );
    } catch (_) {
      CoinService.add(gift.coinCost);

      if (mounted) {
        _showMessage('Could not send this gift. Your coins were returned.');
      }
    } finally {
      if (mounted) {
        setState(() {
          _sending = false;
        });
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Send a gift',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: scheme.primaryContainer.withValues(alpha: .55),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Icon(Icons.monetization_on_rounded, color: scheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Balance: ${CoinService.balance} coins',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Choose a gift',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 10),
          Text(
            'The recipient will receive this gift as an activity in their Pulse.',
            style: TextStyle(
              color: scheme.onSurface.withValues(alpha: .62),
              height: 1.35,
            ),
          ),
          const SizedBox(height: 14),
          for (final gift in GiftCatalogService.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  leading: Container(
                    width: 48,
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer.withValues(alpha: .5),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Text(
                      gift.emoji,
                      style: const TextStyle(fontSize: 25),
                    ),
                  ),
                  title: Text(
                    gift.name,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text('${gift.coinCost} coins'),
                  trailing: FilledButton(
                    onPressed: _sending ? null : () => _send(gift),
                    child: _sending
                        ? const SizedBox(
                            width: 17,
                            height: 17,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Send'),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
