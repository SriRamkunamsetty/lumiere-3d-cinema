import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../shared/models/cinema_models.dart';
import '../../../shared/providers/app_providers.dart';

class TicketsScreen extends ConsumerWidget {
  const TicketsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ticketsAsync = ref.watch(userTicketsProvider);
    final repo = ref.read(cinemaRepositoryProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('My Tickets')),
      body: !repo.isConfigured || repo.currentUser == null
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Sign in with a configured Supabase backend to view confirmed bookings and digital QR tickets.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
            )
          : ticketsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator(color: AppColors.gold)),
              error: (err, _) => Center(child: Text('Error loading tickets: $err')),
              data: (tickets) {
                if (tickets.isEmpty) {
                  return const Center(child: Text('No tickets booked yet.'));
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  itemCount: tickets.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 16),
                  itemBuilder: (context, idx) => _DigitalTicketCard(ticket: tickets[idx]),
                );
              },
            ),
    );
  }
}

class _DigitalTicketCard extends StatelessWidget {
  const _DigitalTicketCard({required this.ticket});

  final BookingTicketRecord ticket;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.lg),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.45)),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('LUMIERE', style: TextStyle(letterSpacing: 3, fontSize: 11, color: AppColors.gold, fontWeight: FontWeight.w700)),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: (ticket.status == 'confirmed' ? AppColors.success : AppColors.warning).withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                ),
                child: Text(
                  ticket.status.toUpperCase(),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: ticket.status == 'confirmed' ? AppColors.success : AppColors.warning,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(ticket.movieTitle, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('${ticket.cinemaName} • ${ticket.hallName}', style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
          const SizedBox(height: 6),
          Text(DateFormat('EEE, d MMM yyyy • hh:mm a').format(ticket.startsAt), style: const TextStyle(fontSize: 12.5, color: AppColors.gold)),
          const Divider(height: 24, color: AppColors.hairline),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('SEATS', style: TextStyle(fontSize: 10, letterSpacing: 1.4, color: AppColors.textTertiary)),
                    const SizedBox(height: 2),
                    Text(ticket.seatCodes.join(', '), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 10),
                    Text('Booking ID: ${ticket.bookingCode}', style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                    Text('Paid: ${CurrencyFormatter.formatPaise(ticket.totalPaise)}', style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                  ],
                ),
              ),
              if (ticket.qrPayload != null && ticket.qrPayload!.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(AppRadii.sm),
                  ),
                  child: QrImageView(
                    data: ticket.qrPayload!,
                    version: QrVersions.auto,
                    size: 92,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
