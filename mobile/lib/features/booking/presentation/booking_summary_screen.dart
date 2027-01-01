import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../shared/models/cinema_models.dart';
import '../../../shared/providers/app_providers.dart';
import '../../../shared/widgets/liquid_motion.dart';

enum _PaymentMethod { gpay, phonepe, paytm, upiId, card, wallet, netbanking }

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

  _PaymentMethod _method = _PaymentMethod.gpay;
  String _selectedBank = 'HDFC';
  String _selectedWallet = 'Amazon Pay';
  final TextEditingController _upiCtrl = TextEditingController();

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
    _upiCtrl.dispose();
    super.dispose();
  }

  String get _methodLabel {
    switch (_method) {
      case _PaymentMethod.gpay:
        return 'Google Pay';
      case _PaymentMethod.phonepe:
        return 'PhonePe';
      case _PaymentMethod.paytm:
        return 'Paytm UPI';
      case _PaymentMethod.upiId:
        return _upiCtrl.text.trim().isNotEmpty ? _upiCtrl.text.trim() : 'UPI ID';
      case _PaymentMethod.card:
        return 'Card';
      case _PaymentMethod.wallet:
        return _selectedWallet;
      case _PaymentMethod.netbanking:
        return '$_selectedBank Netbanking';
    }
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
                'Preview booking ${widget.pendingBooking.bookingCode} confirmed via $_methodLabel! Seats marked booked in 3D.',
              ),
            ),
          );
          context.go('/tickets');
        }
        return;
      }

      final order = await repo.createRazorpayOrder(widget.pendingBooking.bookingId);
      if (mounted) {
        setState(() {
          _statusNote =
              'Razorpay order ${order['order_id']} created for $_methodLabel. Complete native checkout to trigger server-side HMAC verification.';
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
    final repo = ref.watch(cinemaRepositoryProvider);
    final bannerColor = expired ? AppColors.error : const Color(0xFFD97706);

    return Scaffold(
      backgroundColor: context.bg,
      appBar: AppBar(
        backgroundColor: context.bg,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Payment', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: context.ink)),
            Text(
              '${widget.seats.length} ${widget.seats.length == 1 ? 'ticket' : 'tickets'} • ${CurrencyFormatter.formatPaise(b.totalPaise)}',
              style: TextStyle(fontSize: 11.5, color: context.mutedText),
            ),
          ],
        ),
        leading: BackButton(onPressed: _releaseAndBack),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 14),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: bannerColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.timer_rounded, color: bannerColor, size: 14),
                const SizedBox(width: 4),
                Text(
                  expired ? 'EXPIRED' : '$mins:$secs',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: bannerColor),
                ),
              ],
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, 120),
        children: [
          // Order Summary Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(AppRadii.lg),
              border: Border.all(color: context.borderCol),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF7C3AED), Color(0xFFEC4899)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.movie_filter_rounded, color: Colors.white, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.movie?.title ?? 'Movie',
                            style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: context.ink),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${widget.showtime.cinema.name} • ${DateFormat('d MMM, hh:mm a').format(widget.showtime.startsAt)}',
                            style: TextStyle(color: context.mutedText, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      widget.seats.map((s) => s.seatCode).join(', '),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: context.isDark ? const Color(0xFF93C5FD) : const Color(0xFF2563EB),
                      ),
                    ),
                  ],
                ),
                Divider(height: 22, color: context.borderCol),
                _RowLine('Tickets (${widget.seats.length})', CurrencyFormatter.formatPaise(b.subtotalPaise)),
                const SizedBox(height: 6),
                _RowLine('Convenience fee', CurrencyFormatter.formatPaise(b.convenienceFeePaise)),
                const SizedBox(height: 6),
                _RowLine('GST', CurrencyFormatter.formatPaise(b.taxPaise)),
                Divider(height: 20, color: context.borderCol),
                _RowLine('Amount payable', CurrencyFormatter.formatPaise(b.totalPaise), bold: true),
              ],
            ),
          ),

          const SizedBox(height: 14),

          // Colorful Bank Cashback Strip
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: context.isDark
                    ? const [Color(0xFF1E1B4B), Color(0xFF31103F)]
                    : const [Color(0xFFEEF2FF), Color(0xFFFDF2F8)],
              ),
              borderRadius: BorderRadius.circular(AppRadii.md),
              border: Border.all(
                color: context.isDark ? const Color(0xFF4338CA) : const Color(0xFFC7D2FE),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(colors: [Color(0xFF7C3AED), Color(0xFFEC4899)]),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.local_offer_rounded, color: Colors.white, size: 16),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Up to ₹150 cashback available on UPI & Axis/ICICI Cards',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: context.ink),
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: context.mutedText, size: 18),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Section: Preferred UPI Apps (Colorful Brand Badges!)
          const _SectionHeader(title: 'Pay by UPI', badge: 'INSTANT'),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(AppRadii.lg),
              border: Border.all(color: context.borderCol),
            ),
            child: Column(
              children: [
                _BrandPaymentRow(
                  selected: _method == _PaymentMethod.gpay,
                  logo: const _GPayLogo(),
                  title: 'Google Pay',
                  subtitle: 'Instant UPI • Cashback eligible',
                  tag: 'Recommended',
                  tagColor: const Color(0xFF16A34A),
                  onTap: () => setState(() => _method = _PaymentMethod.gpay),
                ),
                _ThinDivider(context.borderCol),
                _BrandPaymentRow(
                  selected: _method == _PaymentMethod.phonepe,
                  logo: const _PhonePeLogo(),
                  title: 'PhonePe',
                  subtitle: 'Fast UPI checkout',
                  onTap: () => setState(() => _method = _PaymentMethod.phonepe),
                ),
                _ThinDivider(context.borderCol),
                _BrandPaymentRow(
                  selected: _method == _PaymentMethod.paytm,
                  logo: const _PaytmLogo(),
                  title: 'Paytm UPI',
                  subtitle: 'Paytm app or UPI wallet',
                  onTap: () => setState(() => _method = _PaymentMethod.paytm),
                ),
                _ThinDivider(context.borderCol),
                _BrandPaymentRow(
                  selected: _method == _PaymentMethod.upiId,
                  logo: const _BhimUpiLogo(),
                  title: 'Add new UPI ID',
                  subtitle: 'Enter any @okaxis, @ybl, @ibl ID',
                  onTap: () => setState(() => _method = _PaymentMethod.upiId),
                  expandedChild: Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: TextField(
                      controller: _upiCtrl,
                      onChanged: (_) => setState(() {}),
                      style: TextStyle(fontSize: 13.5, color: context.ink),
                      decoration: InputDecoration(
                        hintText: 'yourname@okaxis',
                        prefixIcon: const Icon(Icons.alternate_email_rounded, size: 18, color: Color(0xFF2563EB)),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // Section: Cards
          const _SectionHeader(title: 'Credit & Debit Cards'),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(AppRadii.lg),
              border: Border.all(color: context.borderCol),
            ),
            child: _BrandPaymentRow(
              selected: _method == _PaymentMethod.card,
              logo: const _CardBrandLogo(),
              title: 'Add Card',
              subtitle: 'Visa • Mastercard • RuPay • Amex',
              trailingBadges: const _CardMiniChips(),
              onTap: () => setState(() => _method = _PaymentMethod.card),
            ),
          ),

          const SizedBox(height: 18),

          // Section: Wallets & Netbanking
          const _SectionHeader(title: 'More Payment Options'),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(AppRadii.lg),
              border: Border.all(color: context.borderCol),
            ),
            child: Column(
              children: [
                _BrandPaymentRow(
                  selected: _method == _PaymentMethod.wallet,
                  logo: const _WalletBrandLogo(),
                  title: 'Wallets',
                  subtitle: 'Amazon Pay, MobiKwik, Freecharge',
                  onTap: () => setState(() => _method = _PaymentMethod.wallet),
                  expandedChild: Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ('Amazon Pay', const Color(0xFFFF9900)),
                        ('MobiKwik', const Color(0xFF0284C7)),
                        ('Freecharge', const Color(0xFFEA580C)),
                      ].map((w) {
                        final active = _selectedWallet == w.$1;
                        return LiquidTap(
                          onTap: () => setState(() => _selectedWallet = w.$1),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: active ? w.$2 : context.elevBg,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: active ? w.$2 : context.borderCol),
                            ),
                            child: Text(
                              w.$1,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: active ? Colors.white : context.ink,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
                _ThinDivider(context.borderCol),
                _BrandPaymentRow(
                  selected: _method == _PaymentMethod.netbanking,
                  logo: const _NetbankingLogo(),
                  title: 'Netbanking',
                  subtitle: 'HDFC, ICICI, SBI, Axis & 50+ banks',
                  onTap: () => setState(() => _method = _PaymentMethod.netbanking),
                  expandedChild: Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        ('HDFC', const Color(0xFF004C8F)),
                        ('ICICI', const Color(0xFFF37021)),
                        ('SBI', const Color(0xFF280071)),
                        ('Axis', const Color(0xFF97144D)),
                      ].map((bank) {
                        final active = _selectedBank == bank.$1;
                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: LiquidTap(
                              onTap: () => setState(() => _selectedBank = bank.$1),
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                decoration: BoxDecoration(
                                  color: active ? bank.$2 : context.elevBg,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: active ? bank.$2 : context.borderCol),
                                ),
                                child: Column(
                                  children: [
                                    Container(
                                      width: 24,
                                      height: 24,
                                      decoration: BoxDecoration(
                                        color: active ? Colors.white.withValues(alpha: 0.22) : bank.$2,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Center(
                                        child: Text(
                                          bank.$1[0],
                                          style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      bank.$1,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: active ? Colors.white : context.ink,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Razorpay Security Footer Badge
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xFF072654),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Icon(Icons.verified_user_rounded, size: 13, color: Color(0xFF3395FF)),
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  repo.isConfigured
                      ? '100% Secure • Powered by Razorpay'
                      : 'Local preview checkout • Generates instant QR ticket',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: context.mutedText),
                ),
              ),
            ],
          ),

          if (_statusNote != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.accent.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(AppRadii.md),
                border: Border.all(color: AppColors.accent.withValues(alpha: 0.35)),
              ),
              child: Text(_statusNote!, style: TextStyle(fontSize: 12.5, color: context.ink)),
            ),
          ],
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: context.cardBg,
          border: Border(top: BorderSide(color: context.borderCol)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: context.isDark ? 0.35 : 0.06),
              blurRadius: 16,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Row(
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      CurrencyFormatter.formatPaise(b.totalPaise),
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: context.ink, letterSpacing: -0.3),
                    ),
                    Text(
                      _methodLabel,
                      style: TextStyle(fontSize: 11.5, color: context.mutedText, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: SizedBox(
                    height: 50,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0B0B0D),
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: context.borderCol,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                      ),
                      onPressed: expired || _creatingOrder ? null : _initiatePayment,
                      child: _creatingOrder
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.lock_rounded, size: 15, color: Colors.white70),
                                const SizedBox(width: 6),
                                Text(
                                  repo.isConfigured ? 'Pay with Razorpay' : 'Pay Now',
                                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
                                ),
                              ],
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.badge});
  final String title;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          title,
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: context.ink, letterSpacing: -0.1),
        ),
        if (badge != null) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFF16A34A).withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              badge!,
              style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: Color(0xFF16A34A)),
            ),
          ),
        ],
      ],
    );
  }
}

class _ThinDivider extends StatelessWidget {
  const _ThinDivider(this.color);
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 66),
      child: Divider(height: 1, thickness: 0.8, color: color),
    );
  }
}

class _BrandPaymentRow extends StatelessWidget {
  const _BrandPaymentRow({
    required this.selected,
    required this.logo,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.tag,
    this.tagColor,
    this.trailingBadges,
    this.expandedChild,
  });

  final bool selected;
  final Widget logo;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final String? tag;
  final Color? tagColor;
  final Widget? trailingBadges;
  final Widget? expandedChild;

  @override
  Widget build(BuildContext context) {
    return LiquidTap(
      scaleDown: 0.99,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                logo,
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: context.ink)),
                          if (tag != null) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                              decoration: BoxDecoration(
                                color: (tagColor ?? Colors.green).withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                tag!,
                                style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: tagColor ?? Colors.green),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 1.5),
                      Text(subtitle, style: TextStyle(fontSize: 11.5, color: context.mutedText)),
                    ],
                  ),
                ),
                if (trailingBadges != null) ...[
                  trailingBadges!,
                  const SizedBox(width: 8),
                ],
                AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected ? const Color(0xFF2563EB) : context.mutedText.withValues(alpha: 0.6),
                      width: selected ? 6 : 1.5,
                    ),
                  ),
                ),
              ],
            ),
            if (selected && expandedChild != null) expandedChild!,
          ],
        ),
      ),
    );
  }
}

// ── Colorful Recognizable Payment Brand Badges ─────────────────────────────────

class _GPayLogo extends StatelessWidget {
  const _GPayLogo();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Center(
        child: CustomPaint(size: const Size(22, 22), painter: _GoogleGPainter()),
      ),
    );
  }
}

class _GoogleGPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.42;
    const stroke = 3.8;
    final rect = Rect.fromCircle(center: c, radius: r);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    paint.color = const Color(0xFFEA4335); // Red top
    canvas.drawArc(rect, -2.55, 1.85, false, paint);
    paint.color = const Color(0xFFFBBC05); // Yellow left
    canvas.drawArc(rect, 2.35, 1.38, false, paint);
    paint.color = const Color(0xFF34A853); // Green bottom
    canvas.drawArc(rect, 0.72, 1.65, false, paint);
    paint.color = const Color(0xFF4285F4); // Blue right + crossbar
    canvas.drawArc(rect, -0.02, 0.78, false, paint);
    canvas.drawLine(
      Offset(c.dx, c.dy),
      Offset(c.dx + r + 1.5, c.dy),
      Paint()
        ..color = const Color(0xFF4285F4)
        ..strokeWidth = stroke,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _PhonePeLogo extends StatelessWidget {
  const _PhonePeLogo();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: const Color(0xFF5F259F),
        borderRadius: BorderRadius.circular(11),
      ),
      child: const Center(
        child: Text(
          'पे',
          style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900, height: 1),
        ),
      ),
    );
  }
}

class _PaytmLogo extends StatelessWidget {
  const _PaytmLogo();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: const Color(0xFFF0F9FF),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: const Color(0xFFBAE6FD)),
      ),
      child: const Center(
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(text: 'Pay', style: TextStyle(color: Color(0xFF002E6E), fontWeight: FontWeight.w900, fontSize: 9.5)),
              TextSpan(text: 'tm', style: TextStyle(color: Color(0xFF00BAF2), fontWeight: FontWeight.w900, fontSize: 9.5)),
            ],
          ),
        ),
      ),
    );
  }
}

class _BhimUpiLogo extends StatelessWidget {
  const _BhimUpiLogo();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFEA580C), Color(0xFF16A34A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(11),
      ),
      child: const Center(
        child: Text('UPI', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 0.4)),
      ),
    );
  }
}

class _CardBrandLogo extends StatelessWidget {
  const _CardBrandLogo();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1D4ED8), Color(0xFF7C3AED)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(11),
      ),
      child: const Icon(Icons.credit_card_rounded, color: Colors.white, size: 22),
    );
  }
}

class _CardMiniChips extends StatelessWidget {
  const _CardMiniChips();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Mastercard overlapping circles
        SizedBox(
          width: 24,
          height: 15,
          child: Stack(
            children: const [
              Positioned(left: 0, child: CircleAvatar(radius: 7, backgroundColor: Color(0xFFEB001B))),
              Positioned(left: 9, child: CircleAvatar(radius: 7, backgroundColor: Color(0xFFF79E1B))),
            ],
          ),
        ),
        const SizedBox(width: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          decoration: BoxDecoration(
            color: const Color(0xFF1A1F71),
            borderRadius: BorderRadius.circular(3),
          ),
          child: const Text('VISA', style: TextStyle(color: Colors.white, fontSize: 7.5, fontWeight: FontWeight.w900)),
        ),
      ],
    );
  }
}

class _WalletBrandLogo extends StatelessWidget {
  const _WalletBrandLogo();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFF97316), Color(0xFFF59E0B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(11),
      ),
      child: const Icon(Icons.account_balance_wallet_rounded, color: Colors.white, size: 21),
    );
  }
}

class _NetbankingLogo extends StatelessWidget {
  const _NetbankingLogo();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF059669), Color(0xFF0D9488)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(11),
      ),
      child: const Icon(Icons.account_balance_rounded, color: Colors.white, size: 21),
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
      fontSize: bold ? 15 : 12.5,
      fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
      color: bold ? context.ink : context.mutedText,
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: style),
        Text(value, style: style.copyWith(color: context.ink)),
      ],
    );
  }
}
