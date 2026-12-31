import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../shared/models/cinema_models.dart';
import '../../../shared/providers/app_providers.dart';

class BookingSummaryScreen extends ConsumerStatefulWidget {
  const BookingSummaryScreen({
    super.key,
    required this.movie,
    required this.showtime,
    required this.seats,
    required this.pendingBooking,
  });

  final Movie? movie;
  final Showtime showtime;
  final List<ShowSeat> seats;
  final PendingBooking pendingBooking;

  @override
  ConsumerState<BookingSummaryScreen> createState() => _BookingSummaryScreenState();
}

class _BookingSummaryScreenState extends ConsumerState<BookingSummaryScreen> {
  Timer? _timer;
  late Duration _remaining;
  bool _creatingOrder = false;
  String? _statusNote;

  @override
  void initState() {
    super.initState();
    _remaining = widget.pendingBooking.expiresAt.difference(DateTime.now());
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final left = widget.pendingBooking.expiresAt.difference(DateTime.now());
      if (mounted) {
        setState(() => _remaining = left.isNegative ? Duration.zero : left);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _initiatePayment() async {
    final repo = ref.read(cinemaRepositoryProvider);
    setState(() {
      _creatingOrder = true;
      _statusNote = null;
    });
    try {
      if (!repo.isConfigured) {
        await repo.confirmLocalBooking(
          movie: widget.movie,
          showtime: widget.showtime,
          seats: widget.seats,
          pending: widget.pendingBooking,
        );
        ref.invalidate(userTicketsProvider);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Preview booking ${widget.pendingBooking.bookingCode} confirmed! Seats marked booked in 3D.',
              ),
            ),
          );
          context.go('/tickets');
        }
        return;
      }

      final order = await repo.createRazorpayOrder(widget.pendingBooking.bookingId);
      // Production flow launches Razorpay Checkout SDK with `order['key_id']` & `order['order_id']`
      // and then calls `repo.verifyRazorpayPayment(...)` with the callback signature.
      if (mounted) {
        setState(() {
          _statusNote =
              'Razorpay order ${order['order_id']} created. Complete native checkout to trigger server-side HMAC verification.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _statusNote = 'Payment initialization failed: $e');
      }
    } finally {
      if (mounted) setState(() => _creatingOrder = false);
    }
  }

  Future<void> _releaseAndBack() async {
    await ref.read(cinemaRepositoryProvider).releaseHold(widget.pendingBooking.bookingId);
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final mins = _remaining.inMinutes.remainder(60).toString().padLeft(2, '0');
    final secs = _remaining.inSeconds.remainder(60).toString().padLeft(2, '0');
    final expired = _remaining == Duration.zero;
    final b = widget.pendingBooking;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Booking Summary'),
        leading: BackButton(onPressed: _releaseAndBack),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          // Hold Timer Banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: (expired ? AppColors.error : AppColors.warning).withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(AppRadii.md),
              border: Border.all(color: expired ? AppColors.error : AppColors.warning),
            ),
            child: Row(
              children: [
                Icon(Icons.timer_outlined, color: expired ? AppColors.error : AppColors.warning, size: 18),
                const SizedBox(width: 8),
                Text(
                  expired
                      ? 'Seat reservation expired. Please re-select seats.'
                      : 'Seats locked for $mins:$secs  •  Ref ${b.bookingCode}',
                  style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.movie?.title ?? 'Movie', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text('${widget.showtime.cinema.name} • ${widget.showtime.hall.name}',
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                  const SizedBox(height: 4),
                  Text(DateFormat('EEE, d MMM yyyy • hh:mm a').format(widget.showtime.startsAt),
                      style: const TextStyle(color: AppColors.gold, fontSize: 12.5)),
                  const Divider(height: 24, color: AppColors.hairline),
                  _RowLine('Seats (${widget.seats.length})', widget.seats.map((s) => s.seatCode).join(', ')),
                  const SizedBox(height: 8),
                  _RowLine('Tickets Subtotal', CurrencyFormatter.formatPaise(b.subtotalPaise)),
                  const SizedBox(height: 8),
                  _RowLine('Convenience Fee', CurrencyFormatter.formatPaise(b.convenienceFeePaise)),
                  const SizedBox(height: 8),
                  _RowLine('Taxes (GST)', CurrencyFormatter.formatPaise(b.taxPaise)),
                  const Divider(height: 24, color: AppColors.hairline),
                  _RowLine('Total Payable', CurrencyFormatter.formatPaise(b.totalPaise), bold: true),
                ],
              ),
            ),
          ),

          if (_statusNote != null) ...[
            const SizedBox(height: 16),
            Text(_statusNote!, style: const TextStyle(fontSize: 12.5, color: AppColors.gold)),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: ElevatedButton(
            onPressed: expired || _creatingOrder ? null : _initiatePayment,
            child: _creatingOrder
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : Text('PAY ${CurrencyFormatter.formatPaise(b.totalPaise)} WITH RAZORPAY'),
          ),
        ),
      ),
    );
  }
}

class _RowLine extends StatelessWidget {
  const _RowLine(this.label, this.value, {this.bold = false});

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: bold ? 16 : 13.5,
      fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
      color: bold ? AppColors.textPrimary : AppColors.textSecondary,
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [Text(label, style: style), Text(value, style: style)],
    );
  }
}
