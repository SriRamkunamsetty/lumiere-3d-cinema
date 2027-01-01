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

    return Scaffold(
      backgroundColor: context.bg,
      appBar: AppBar(title: const Text('My Tickets')),
      body: ticketsAsync.when(
        loading: () => Center(child: CircularProgressIndicator(color: context.ink)),
        error: (err, _) => Center(
          child: Text('Error loading tickets: $err', style: TextStyle(color: context.mutedText)),
        ),
        data: (tickets) {
          if (tickets.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.confirmation_num_outlined, size: 48, color: context.mutedText),
                    const SizedBox(height: 12),
                    Text(
                      'No tickets booked yet',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: context.ink),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Pick a movie and reserve luxury sofa seats in the 3D auditorium.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: context.mutedText, fontSize: 13),
                    ),
                  ],
                ),
              ),
            );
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
    final isConfirmed = ticket.status == 'confirmed';
    final statusColor = isConfirmed ? AppColors.success : AppColors.warning;

    return Container(
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(AppRadii.xl),
        border: Border.all(color: context.borderCol),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'LUMIERE',
                style: TextStyle(
                  letterSpacing: 3,
                  fontSize: 11,
                  color: context.mutedText,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                ),
                child: Text(
                  ticket.status.toUpperCase(),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            ticket.movieTitle,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: context.ink,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${ticket.cinemaName} • ${ticket.hallName}',
            style: TextStyle(fontSize: 12.5, color: context.mutedText),
          ),
          const SizedBox(height: 6),
          Text(
            DateFormat('EEE, d MMM yyyy • hh:mm a').format(ticket.startsAt),
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: context.ink),
          ),
          Divider(height: 24, color: context.borderCol),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SEATS',
                      style: TextStyle(fontSize: 10, letterSpacing: 1.4, color: context.mutedText),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      ticket.seatCodes.join(', '),
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: context.ink),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Booking ID: ${ticket.bookingCode}',
                      style: TextStyle(fontSize: 11.5, color: context.mutedText),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Paid: ${CurrencyFormatter.formatPaise(ticket.totalPaise)}',
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: context.ink),
                    ),
                  ],
                ),
              ),
              if (ticket.qrPayload != null && ticket.qrPayload!.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(AppRadii.md),
                    border: Border.all(color: context.borderCol),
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
