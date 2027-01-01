import 'dart:async';
import 'dart:convert';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../config/app_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/pricing_calculator.dart';
import '../../../shared/models/cinema_models.dart';
import '../../../shared/providers/app_providers.dart';
import '../../../shared/services/local_cinema_server.dart';
import '../../../shared/widgets/liquid_motion.dart';
import '../../../shared/widgets/smart_movie_image.dart';
import '../../seat_selection/presentation/accessible_seat_map_view.dart';
import 'share_seat_map_sheet.dart';

/// Luxury Real-Time 3D Cinema Seat Selection Experience:
/// • Full dynamic Light & Dark mode color adaptation across every floating glass capsule & sheet
/// • Fluid morphing Seat Control Pill: whichever option you tap (Seat Map / View Legend / Reset)
///   smoothly expands into the glowing champagne-gold featured pill while the others compact!
/// • Bulletproof Seat Map Share Sheet (900ms fallback ensures it ALWAYS opens with 3D or 2D map)
/// • Transparent 3D glossy blue twin recliner + dynamic live pricing & expandable breakdown
class Cinema3DScreen extends ConsumerStatefulWidget {
  const Cinema3DScreen({super.key, this.movie, this.showtime});

  final Movie? movie;
  final Showtime? showtime;

  @override
  ConsumerState<Cinema3DScreen> createState() => _Cinema3DScreenState();
}

class _Cinema3DScreenState extends ConsumerState<Cinema3DScreen> {
  WebViewController? _webCtrl;
  RealtimeChannel? _seatChannel;
  Timer? _snapshotTimeout;

  late Showtime? _activeShowtime;
  String? _serverBaseUrl;
  bool _sceneReady = false;
  bool _pageLoading = true;
  bool _showAccessible2D = false;
  bool _isHoldingSeats = false;
  bool _capturingSnapshot = false;
  bool _trailerPlaying = true;
  bool _trailerMuted = true;
  bool _breakdownExpanded = false;
  String _cameraMode = 'overview';
  String _activePillAction = 'seat_map'; // 'seat_map' | 'legend' | 'reset'
  String? _webError;

  List<ShowSeat> _seats = const [];
  final Map<String, ShowSeat> _selectedBySeatId = {};

  CinemaPriceBreakdown get _pricing => CinemaPriceBreakdown.calculate(
        seats: _selectedBySeatId.values.toList(),
        perSeatFeePaise: _activeShowtime?.convenienceFeePaise ?? 3500,
        taxRatePercent: _activeShowtime?.taxRatePercent ?? 18,
      );

  @override
  void initState() {
    super.initState();
    _activeShowtime = widget.showtime;
    _seats = _buildLocalBlenderSeats();
    _initEmbeddedWebView();
    _loadRealtimeInventory();
  }

  /// Exact 68-seat layout matching `blender/source/lumiere_auditorium.blend` & `SeatManager.ts`.
  List<ShowSeat> _buildLocalBlenderSeats() {
    final result = <ShowSeat>[];
    final rows = [
      ('A', 10),
      ('B', 10),
      ('C', 10),
      ('D', 10),
      ('E', 10),
      ('F', 10),
      ('G', 8),
    ];
    for (int r = 0; r < rows.length; r++) {
      final label = rows[r].$1;
      final count = rows[r].$2;
      for (int n = 1; n <= count; n++) {
        final code = '$label$n';
        final SeatCategory cat;
        final int price;
        if (label == 'A' && (n == 1 || n == 10)) {
          cat = SeatCategory.accessible;
          price = 32000;
        } else if (label == 'A' || label == 'B') {
          cat = SeatCategory.regular;
          price = 32000;
        } else if (label == 'C' || label == 'D') {
          cat = SeatCategory.premium;
          price = 48000;
        } else if (label == 'E' || label == 'F') {
          cat = SeatCategory.vip;
          price = 72000;
        } else {
          cat = SeatCategory.recliner;
          price = 115000;
        }
        result.add(
          ShowSeat(
            showSeatId: 'local-$code',
            seatId: 'local-$code',
            seatCode: code,
            meshName: 'Seat_$code',
            rowLabel: label,
            rowIndex: r,
            seatNumber: n,
            category: cat,
            pricePaise: price,
            status: SeatStatus.available,
            isAccessible: cat == SeatCategory.accessible,
          ),
        );
      }
    }
    return result;
  }

  String? _resolveTrailerUrl(String? baseUrl) {
    final raw = widget.movie?.primaryTrailer?.videoUrl;
    final isRamayanam = raw == 'local://videos/ramayana.mp4' ||
        (widget.movie?.slug.toLowerCase().contains('ramayan') ?? false) ||
        (widget.movie?.title.toLowerCase().contains('ramayan') ?? false);
    if (isRamayanam && baseUrl != null) {
      return '$baseUrl/videos/ramayana.mp4';
    }
    return (raw != null && raw.isNotEmpty && !raw.startsWith('local://')) ? raw : null;
  }

  Future<void> _initEmbeddedWebView() async {
    try {
      final baseUrl = await LocalCinemaServer.instance.ensureStarted();
      _serverBaseUrl = baseUrl;
      final hallName = _activeShowtime?.hall.name ?? 'Audi 1 — Grand Premiere';
      final trailerUrl = _resolveTrailerUrl(baseUrl);

      final uri = Uri.parse(baseUrl).replace(
        queryParameters: {
          'embed': '1',
          'hall': hallName,
          if (trailerUrl != null && trailerUrl.isNotEmpty) 'trailer': trailerUrl,
        },
      );

      final ctrl = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(const Color(0xFF07070B))
        ..addJavaScriptChannel(
          'CinemaBridge',
          onMessageReceived: (msg) => _handleBridgeEvent(msg.message),
        )
        ..setNavigationDelegate(
          NavigationDelegate(
            onPageFinished: (_) {
              if (mounted) setState(() => _pageLoading = false);
              _pushInitialCinemaConfig();
            },
            onWebResourceError: (err) {
              if (err.isForMainFrame == true && mounted) {
                setState(() {
                  _pageLoading = false;
                  _webError = err.description;
                });
              }
            },
          ),
        )
        ..loadRequest(uri);

      if (mounted) setState(() => _webCtrl = ctrl);
    } catch (e) {
      if (mounted) {
        setState(() {
          _pageLoading = false;
          _webError = e.toString();
        });
      }
    }
  }

  Future<void> _loadRealtimeInventory() async {
    final show = _activeShowtime;
    if (show == null) return;
    final repo = ref.read(cinemaRepositoryProvider);
    if (!repo.isConfigured) return;
    try {
      final fetched = await repo.fetchShowSeats(show.id);
      if (!mounted || fetched.isEmpty) return;
      setState(() => _seats = fetched);
      _pushSeatStatesTo3D();
      _seatChannel?.unsubscribe();
      _seatChannel = repo.subscribeToShowSeats(
        showId: show.id,
        onChange: _handleRealtimeSeatUpdate,
      );
    } catch (_) {}
  }

  void _handleRealtimeSeatUpdate(Map<String, dynamic> row) {
    final seatId = row['seat_id']?.toString();
    if (seatId == null) return;
    final s = row['status']?.toString() ?? 'available';
    final status = switch (s) {
      'held' => SeatStatus.held,
      'booked' => SeatStatus.booked,
      'unavailable' => SeatStatus.unavailable,
      _ => SeatStatus.available,
    };
    setState(() {
      _seats = _seats.map((e) => e.seatId == seatId ? e.copyWith(status: status) : e).toList();
    });
    _pushSeatStatesTo3D();
  }

  void _sendToThreeJs(String type, [Object? payload]) {
    final ctrl = _webCtrl;
    if (ctrl == null) return;
    final msg = jsonEncode({'type': type, if (payload != null) 'payload': payload});
    final escaped = jsonEncode(msg);
    ctrl.runJavaScript('window.__onFlutterMessage && window.__onFlutterMessage($escaped);');
  }

  void _pushInitialCinemaConfig() {
    final uid = ref.read(cinemaRepositoryProvider).currentUserId;
    final quality = ref.read(graphicsQualityProvider);
    final trailerUrl = _resolveTrailerUrl(_serverBaseUrl);
    _sendToThreeJs('loadCinema', {
      'hallName': _activeShowtime?.hall.name ?? 'Audi 1 — Grand Premiere',
      'movieTitle': widget.movie?.title,
      if (trailerUrl != null) 'trailerUrl': trailerUrl,
      'quality': quality,
      'maxTickets': AppConfig.maxTicketsPerBooking,
      if (_seats.isNotEmpty)
        'seats': _seats.map((s) => s.toBridgeJson(currentUserId: uid)).toList(),
    });
  }

  void _pushSeatStatesTo3D() {
    if (!_sceneReady || _seats.isEmpty) return;
    final uid = ref.read(cinemaRepositoryProvider).currentUserId;
    _sendToThreeJs(
      'updateSeatStates',
      _seats.map((s) => s.toBridgeJson(currentUserId: uid)).toList(),
    );
  }

  void _handleBridgeEvent(String raw) {
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final event = decoded['event']?.toString();
      final data = decoded['data'];

      switch (event) {
        case 'onSceneReady':
          if (mounted) {
            setState(() {
              _sceneReady = true;
              _pageLoading = false;
              _webError = null;
            });
          }
          _pushSeatStatesTo3D();
        case 'onSnapshotReady':
          _snapshotTimeout?.cancel();
          Uint8List? bytes;
          if (data is Map) {
            final dataUrl = data['dataUrl']?.toString() ?? '';
            if (dataUrl.contains(',')) {
              try {
                bytes = base64Decode(dataUrl.split(',').last);
              } catch (_) {
                bytes = null;
              }
            }
          }
          if (mounted) {
            setState(() => _capturingSnapshot = false);
            _openShareSheet(bytes);
          }
        case 'onSeatSelected':
          if (data is Map) {
            final seatId = data['seatId']?.toString() ?? '';
            final seatCode = (data['seatCode'] ?? '').toString();
            final matched = _seats.where((s) => s.seatId == seatId || s.seatCode == seatCode);
            final seatObj = matched.isNotEmpty
                ? matched.first
                : ShowSeat(
                    showSeatId: seatId,
                    seatId: seatId,
                    seatCode: seatCode,
                    meshName: (data['meshName'] ?? '').toString(),
                    rowLabel: (data['rowLabel'] ?? 'A').toString(),
                    rowIndex: 0,
                    seatNumber: ((data['seatNumber'] as num?) ?? 1).toInt(),
                    category: SeatCategory.values.firstWhere(
                      (e) => e.name == data['category'],
                      orElse: () => SeatCategory.regular,
                    ),
                    pricePaise: ((data['pricePaise'] as num?) ?? 0).toInt(),
                    status: SeatStatus.available,
                    isAccessible: data['isAccessible'] == true,
                  );
            HapticFeedback.selectionClick();
            setState(() => _selectedBySeatId[seatObj.seatId] = seatObj);
          }
        case 'onSeatDeselected':
          if (data is Map) {
            final id = data['seatId']?.toString();
            final code = data['seatCode']?.toString();
            setState(() {
              _selectedBySeatId.removeWhere((k, v) => k == id || (code != null && v.seatCode == code));
            });
          }
        case 'onBestSeatsRecommended':
          if (data is Map && data['seats'] is List) {
            final list = data['seats'] as List;
            setState(() {
              _selectedBySeatId.clear();
              for (final item in list) {
                if (item is Map) {
                  final code = item['seatCode']?.toString() ?? '';
                  final match = _seats.where((s) => s.seatCode == code);
                  if (match.isNotEmpty) {
                    _selectedBySeatId[match.first.seatId] = match.first;
                  }
                }
              }
            });
          }
        case 'onCameraModeChanged':
          if (data is Map && data['mode'] != null && mounted) {
            setState(() => _cameraMode = data['mode'].toString());
          }
        case 'onTrailerState':
          if (data is Map) {
            setState(() {
              _trailerPlaying = data['playing'] == true;
              _trailerMuted = data['muted'] == true;
            });
          }
      }
    } catch (_) {
      // Never leave Seat Map spinner stuck on any malformed bridge event
      if (_capturingSnapshot && mounted) {
        _snapshotTimeout?.cancel();
        setState(() => _capturingSnapshot = false);
        _openShareSheet(null);
      }
    }
  }

  /// Bulletproof Seat Map launcher: expands the pill, requests 3D full-hall snapshot,
  /// and automatically falls back to the 2D shareable seat map after 900ms if WebView is slow/busy!
  void _triggerShareSeatMap() {
    HapticFeedback.lightImpact();
    setState(() => _activePillAction = 'seat_map');
    if (_capturingSnapshot) return;

    if (!_sceneReady || _showAccessible2D) {
      _openShareSheet(null);
      return;
    }

    setState(() => _capturingSnapshot = true);
    _snapshotTimeout?.cancel();
    _snapshotTimeout = Timer(const Duration(milliseconds: 900), () {
      if (mounted && _capturingSnapshot) {
        setState(() => _capturingSnapshot = false);
        _openShareSheet(null);
      }
    });
    _sendToThreeJs('captureSnapshot');
  }

  void _openShareSheet(Uint8List? snapshotBytes) {
    final codes = _selectedBySeatId.values.map((s) => s.seatCode).toList()..sort();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.cardBg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (_) => ShareSeatMapSheet(
        movie: widget.movie,
        showtime: _activeShowtime,
        selectedSeatCodes: codes,
        estimatedTotalPaise: _pricing.totalPaise,
        allSeats: _seats,
        snapshotBytes: snapshotBytes,
      ),
    );
  }

  void _showLegendSheet() {
    HapticFeedback.lightImpact();
    setState(() => _activePillAction = 'legend');
    final dark = context.isDark;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.cardBg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(color: context.borderCol, borderRadius: BorderRadius.circular(999)),
                ),
              ),
              Text(
                'Seat States & Pricing',
                style: TextStyle(color: context.ink, fontSize: 17.5, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 12),
              const Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  _LegendDetailChip(Color(0xFF2B9BFF), 'Selected', 'Highlighted in cyan'),
                  _LegendDetailChip(Color(0xFF7DD3FC), 'Best Seats', 'Rows D & E sweet spot'),
                  _LegendDetailChip(Color(0xFF6B7280), 'Available', 'Tap to reserve'),
                  _LegendDetailChip(Color(0xFFF59E0B), 'Held', 'Temp. 5 min hold'),
                  _LegendDetailChip(Color(0xFFDC2626), 'Occupied', 'Already booked'),
                ],
              ),
              Divider(height: 22, color: context.borderCol),
              const _TierPriceRow('Executive Classic (Rows A–B)', '₹320', 'Accessible seats A1, A10'),
              const _TierPriceRow('Premium Lounge (Rows C–D)', '₹480', 'Best viewing angle'),
              const _TierPriceRow('VIP Sofa (Rows E–F)', '₹720', 'Plush extra-wide seating'),
              const _TierPriceRow('Club Recliner (Row G)', '₹1,150', 'Motorized full recline'),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: dark ? const Color(0xFF7DD3FC) : const Color(0xFF0284C7),
                    side: BorderSide(color: dark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    _selectBestSeats();
                  },
                  icon: const Icon(Icons.auto_awesome_rounded, size: 17),
                  label: const Text('Auto-Select Best Available Seats'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openShowtimeSwitcher() {
    final current = _activeShowtime;
    if (current == null) return;
    final day = current.startsAt;
    final slots = [
      (11, 0, '2D'),
      (14, 30, '2D'),
      (18, 45, '3D'),
      (22, 15, '2D'),
    ];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.cardBg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Change Showtime',
                style: TextStyle(color: context.ink, fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                '${current.cinema.name} • ${DateFormat('EEE, d MMM').format(day)}',
                style: TextStyle(color: context.mutedText, fontSize: 12.5),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: slots.map((s) {
                  final dt = DateTime(day.year, day.month, day.day, s.$1, s.$2);
                  final active = current.startsAt.hour == s.$1 && current.startsAt.minute == s.$2;
                  return LiquidTap(
                    onTap: () {
                      Navigator.pop(ctx);
                      final updated = Showtime(
                        id: '${current.cinema.id}-${s.$1}${s.$2}',
                        movieId: current.movieId,
                        hall: current.hall,
                        cinema: current.cinema,
                        language: current.language,
                        format: s.$3,
                        startsAt: dt,
                        endsAt: dt.add(Duration(minutes: widget.movie?.durationMinutes ?? 140)),
                        convenienceFeePaise: current.convenienceFeePaise,
                        taxRatePercent: current.taxRatePercent,
                        holdDurationSeconds: current.holdDurationSeconds,
                      );
                      setState(() {
                        _activeShowtime = updated;
                        _selectedBySeatId.clear();
                        _seats = _buildLocalBlenderSeats();
                      });
                      _sendToThreeJs('clearSelection');
                      _loadRealtimeInventory();
                    },
                    child: Container(
                      width: 140,
                      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 10),
                      decoration: BoxDecoration(
                        color: active ? const Color(0xFFF3C66E) : context.elevBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: active ? const Color(0xFFE0A73E) : context.borderCol,
                        ),
                      ),
                      child: Column(
                        children: [
                          Text(
                            DateFormat('hh:mm a').format(dt),
                            style: TextStyle(
                              color: active ? const Color(0xFF1A1204) : context.ink,
                              fontWeight: FontWeight.w800,
                              fontSize: 13.5,
                            ),
                          ),
                          Text(
                            '${s.$3} • Dolby Atmos',
                            style: TextStyle(
                              color: active ? const Color(0xFF3E2D0B) : context.mutedText,
                              fontSize: 10.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _setCamera(String mode) {
    HapticFeedback.selectionClick();
    setState(() => _cameraMode = mode);
    _sendToThreeJs('setCameraMode', {'mode': mode});
  }

  void _selectBestSeats() {
    HapticFeedback.lightImpact();
    setState(() => _cameraMode = 'screen_view');
    _sendToThreeJs('recommendBestSeats');
  }

  void _resetSelection() {
    HapticFeedback.lightImpact();
    setState(() {
      _activePillAction = 'reset';
      _selectedBySeatId.clear();
      _breakdownExpanded = false;
    });
    _sendToThreeJs('clearSelection');
  }

  void _toggleSeatFrom2D(ShowSeat seat) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_selectedBySeatId.containsKey(seat.seatId)) {
        _selectedBySeatId.remove(seat.seatId);
      } else {
        _selectedBySeatId[seat.seatId] = seat;
      }
    });
    if (_sceneReady) {
      _sendToThreeJs('toggleSeat', {'seatCode': seat.seatCode});
    }
  }

  Future<void> _proceedToBooking() async {
    final show = _activeShowtime;
    final repo = ref.read(cinemaRepositoryProvider);
    if (show == null || _selectedBySeatId.isEmpty) return;

    HapticFeedback.mediumImpact();
    setState(() => _isHoldingSeats = true);
    try {
      final pending = repo.isConfigured
          ? await repo.holdSeats(showId: show.id, seatIds: _selectedBySeatId.keys.toList())
          : await repo.holdSeatsLocal(showId: show.id, seats: _selectedBySeatId.values.toList());
      if (!mounted) return;
      context.push('/booking-summary', extra: {
        'movie': widget.movie,
        'showtime': show,
        'seats': _selectedBySeatId.values.toList(),
        'pendingBooking': pending,
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _isHoldingSeats = false);
    }
  }

  @override
  void dispose() {
    _snapshotTimeout?.cancel();
    _seatChannel?.unsubscribe();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final selectedSeats = _selectedBySeatId.values.toList()
      ..sort((a, b) => a.seatCode.compareTo(b.seatCode));
    final pricing = _pricing;
    final show = _activeShowtime;
    final topPad = MediaQuery.paddingOf(context).top;
    final botPad = MediaQuery.paddingOf(context).bottom;

    // Adaptive dynamic theme tokens for EVERY floating glass capsule!
    final glassBgTop = dark ? const Color(0xDC1B1F2D) : const Color(0xEBFFFFFF);
    final glassBgBot = dark ? const Color(0xE80D0F18) : const Color(0xDCF6F4EF);
    final glassBorder = dark ? Colors.white.withValues(alpha: 0.20) : Colors.black.withValues(alpha: 0.10);
    final dockBorder = dark ? const Color(0xFFF3C66E).withValues(alpha: 0.42) : const Color(0xFFD6A445).withValues(alpha: 0.55);
    final ink = dark ? Colors.white : const Color(0xFF0E0E12);
    final inkMuted = dark ? Colors.white70 : const Color(0xFF565664);
    final inkSubtle = dark ? Colors.white54 : const Color(0xFF727280);
    final dividerCol = dark ? Colors.white.withValues(alpha: 0.15) : Colors.black.withValues(alpha: 0.10);
    final goldAccent = dark ? const Color(0xFFF5CC78) : const Color(0xFFB57C14);
    final shadowAlpha = dark ? 0.55 : 0.16;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: context.bg,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Full-Screen 3D Auditorium OR Adaptive 2D Seat Map
            if (_showAccessible2D)
              Padding(
                padding: EdgeInsets.only(top: topPad + 76, bottom: botPad + 206),
                child: AccessibleSeatMapView(
                  seats: _seats,
                  selectedSeatIds: _selectedBySeatId.keys.toSet(),
                  onToggleSeat: _toggleSeatFrom2D,
                ),
              )
            else ...[
              if (_webCtrl != null) WebViewWidget(controller: _webCtrl!),
              if (_pageLoading && _webError == null)
                Positioned.fill(
                  child: ColoredBox(
                    color: context.bg,
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(color: goldAccent, strokeWidth: 2.2),
                          const SizedBox(height: 14),
                          Text(
                            'Entering 3D Auditorium...',
                            style: TextStyle(color: inkMuted, fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],

            // Subtle dynamic edge vignette for effortless contrast
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 170,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        (dark ? const Color(0xFF06060A) : Colors.white).withValues(alpha: dark ? 0.78 : 0.65),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // ── 1. ADAPTIVE FLOATING GLASS TOP NAVIGATION PANEL ───────────────────
            Positioned(
              top: topPad + 8,
              left: 10,
              right: 10,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        padding: const EdgeInsets.fromLTRB(6, 7, 10, 7),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: [glassBgTop, glassBgBot]),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: glassBorder, width: 0.9),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: shadowAlpha * 0.65),
                              blurRadius: 18,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: Icon(Icons.arrow_back_ios_new_rounded, color: ink, size: 18),
                              onPressed: () => context.pop(),
                            ),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(18),
                              child: SizedBox(
                                width: 34,
                                height: 42,
                                child: SmartMovieImage(source: widget.movie?.posterUrl ?? ''),
                              ),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          widget.movie?.title ?? '3D Auditorium',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(color: ink, fontSize: 14, fontWeight: FontWeight.w800, letterSpacing: -0.2),
                                        ),
                                      ),
                                      const SizedBox(width: 5),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFD4AF66).withValues(alpha: dark ? 0.22 : 0.16),
                                          borderRadius: BorderRadius.circular(5),
                                          border: Border.all(color: goldAccent.withValues(alpha: 0.55)),
                                        ),
                                        child: Text(
                                          show?.format ?? '3D',
                                          style: TextStyle(color: goldAccent, fontSize: 8.5, fontWeight: FontWeight.w800),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          show?.cinema.name ?? 'Lumiere Royale',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(color: inkMuted, fontSize: 10.5),
                                        ),
                                      ),
                                      if (show != null) ...[
                                        Text(' • ', style: TextStyle(color: inkSubtle, fontSize: 10)),
                                        GestureDetector(
                                          onTap: _openShowtimeSwitcher,
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                DateFormat('d MMM, hh:mm a').format(show.startsAt),
                                                style: TextStyle(
                                                  color: dark ? const Color(0xFF7DD3FC) : const Color(0xFF0284C7),
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              Icon(
                                                Icons.keyboard_arrow_down_rounded,
                                                size: 13,
                                                color: dark ? const Color(0xFF7DD3FC) : const Color(0xFF0284C7),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 4),
                            // Quick Light/Dark theme switch directly inside the 3D auditorium!
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                              tooltip: dark ? 'Switch to Light Mode' : 'Switch to Dark Mode',
                              icon: Icon(dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded, size: 17, color: ink),
                              onPressed: () => ref.read(themeModeProvider.notifier).setMode(dark ? ThemeMode.light : ThemeMode.dark),
                            ),
                            const SizedBox(width: 2),
                            LiquidTap(
                              onTap: () => setState(() => _showAccessible2D = !_showAccessible2D),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                                decoration: BoxDecoration(
                                  color: _showAccessible2D
                                      ? (dark ? const Color(0xFFF3C66E) : const Color(0xFF0E0E12))
                                      : (dark ? Colors.white.withValues(alpha: 0.12) : Colors.black.withValues(alpha: 0.06)),
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(color: _showAccessible2D ? Colors.transparent : glassBorder),
                                ),
                                child: Text(
                                  _showAccessible2D ? '3D' : '2D',
                                  style: TextStyle(
                                    color: _showAccessible2D ? (dark ? Colors.black : Colors.white) : ink,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Adaptive Camera Modes & Trailer Control Strip
                  if (!_showAccessible2D && _sceneReady) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                color: dark ? const Color(0xA60E1019) : const Color(0xD9FFFFFF),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: glassBorder),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _CamPill(label: 'Hall', active: _cameraMode == 'overview', dark: dark, onTap: () => _setCamera('overview')),
                                  _CamPill(label: 'Front', active: _cameraMode == 'front', dark: dark, onTap: () => _setCamera('front')),
                                  _CamPill(label: 'My View', active: _cameraMode == 'screen_view', dark: dark, onTap: () => _setCamera('screen_view')),
                                  _CamPill(label: 'Best', active: false, dark: dark, accent: dark ? const Color(0xFF7DD3FC) : const Color(0xFF0284C7), onTap: _selectBestSeats),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const Spacer(),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              padding: const EdgeInsets.symmetric(horizontal: 2),
                              decoration: BoxDecoration(
                                color: dark ? const Color(0xA60E1019) : const Color(0xD9FFFFFF),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: glassBorder),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    constraints: const BoxConstraints(minWidth: 34, minHeight: 32),
                                    icon: Icon(_trailerPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded, color: ink, size: 18),
                                    onPressed: () => _sendToThreeJs(_trailerPlaying ? 'pauseTrailer' : 'playTrailer'),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    constraints: const BoxConstraints(minWidth: 34, minHeight: 32),
                                    icon: Icon(_trailerMuted ? Icons.volume_off_rounded : Icons.volume_up_rounded, color: ink, size: 16),
                                    onPressed: () => _sendToThreeJs('setMuted', {'muted': !_trailerMuted}),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            // ── 2. DUAL STACKED ADAPTIVE FLOATING GLASS CAPSULES ──────────────────
            Positioned(
              left: 10,
              right: 10,
              bottom: (botPad > 0 ? botPad : 10) + 6,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Expandable Dynamic Price Breakdown Drawer
                  AnimatedSize(
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutQuart,
                    child: _breakdownExpanded
                        ? Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(20),
                              child: BackdropFilter(
                                filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 220),
                                  width: double.infinity,
                                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(colors: [glassBgTop, glassBgBot]),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(color: dockBorder),
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _PriceLine('Original Ticket Price (${pricing.seatCount} seats)', CurrencyFormatter.formatPaise(pricing.originalSubtotalPaise), dark: dark),
                                      if (pricing.hasDiscount)
                                        _PriceLine(
                                          '${pricing.discountLabel} (${pricing.discountPercent}% OFF)',
                                          '- ${CurrencyFormatter.formatPaise(pricing.discountPaise)}',
                                          accent: dark ? const Color(0xFF34D399) : const Color(0xFF059669),
                                          dark: dark,
                                        ),
                                      _PriceLine('Convenience Fee', CurrencyFormatter.formatPaise(pricing.convenienceFeePaise), dark: dark),
                                      _PriceLine('Taxes (GST)', CurrencyFormatter.formatPaise(pricing.taxPaise), dark: dark),
                                      Divider(height: 16, color: dividerCol),
                                      _PriceLine(
                                        'Final Payable',
                                        CurrencyFormatter.formatPaise(pricing.totalPaise),
                                        bold: true,
                                        dark: dark,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),

                  // ── UPPER CAPSULE: FLUID MORPHING EXPANDING ACTIONS ───────────────────
                  // Whichever of Seat Map / View Legend / Reset is tapped smoothly EXPANDS
                  // into the featured glowing champagne-gold pill while the other 2 compact!
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(999),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [glassBgTop, glassBgBot],
                          ),
                          border: Border.all(color: glassBorder, width: 0.9),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: shadowAlpha),
                              blurRadius: 22,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            // Compact stacked legend dots
                            Padding(
                              padding: const EdgeInsets.only(left: 8, right: 6),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _MiniLegendRow(const Color(0xFF2B9BFF), 'Selected', inkMuted),
                                  const SizedBox(height: 2),
                                  _MiniLegendRow(const Color(0xFF6B7280), 'Available', inkMuted),
                                  const SizedBox(height: 2),
                                  _MiniLegendRow(const Color(0xFFDC2626), 'Occupied', inkMuted),
                                ],
                              ),
                            ),
                            _VRule(dividerCol),

                            // 1. Seat Map (Morphs large when active!)
                            _MorphingPillOption(
                              active: _activePillAction == 'seat_map',
                              dark: dark,
                              ink: ink,
                              inkMuted: inkMuted,
                              goldAccent: goldAccent,
                              icon: Icons.share_rounded,
                              shortLabel: 'Map',
                              title: 'Seat Map',
                              subtitle: 'Share with Friends',
                              showNewBadge: true,
                              loading: _capturingSnapshot,
                              onTap: _triggerShareSeatMap,
                            ),
                            _VRule(dividerCol),

                            // 2. View Legend (Morphs large when active!)
                            _MorphingPillOption(
                              active: _activePillAction == 'legend',
                              dark: dark,
                              ink: ink,
                              inkMuted: inkMuted,
                              goldAccent: goldAccent,
                              icon: Icons.list_alt_rounded,
                              shortLabel: 'Legend',
                              title: 'View Legend',
                              subtitle: 'States & Pricing',
                              onTap: _showLegendSheet,
                            ),
                            _VRule(dividerCol),

                            // 3. Reset (Morphs large when active!)
                            _MorphingPillOption(
                              active: _activePillAction == 'reset',
                              dark: dark,
                              ink: ink,
                              inkMuted: inkMuted,
                              goldAccent: goldAccent,
                              icon: Icons.refresh_rounded,
                              shortLabel: 'Reset',
                              title: 'Reset',
                              subtitle: 'Clear Seats',
                              onTap: _resetSelection,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 9),

                  // ── LOWER ADAPTIVE LUXURY GLASS BOOKING SUMMARY DOCK ──────────────────
                  ClipRRect(
                    borderRadius: BorderRadius.circular(30),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 26, sigmaY: 26),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        width: double.infinity,
                        padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(30),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [glassBgTop, glassBgBot],
                          ),
                          border: Border.all(color: dockBorder, width: 1.05),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: shadowAlpha * 1.1),
                              blurRadius: 28,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: selectedSeats.isEmpty
                                  ? null
                                  : () => setState(() => _breakdownExpanded = !_breakdownExpanded),
                              child: Padding(
                                padding: const EdgeInsets.only(top: 2, bottom: 8),
                                child: Container(
                                  width: 34,
                                  height: 3.5,
                                  decoration: BoxDecoration(
                                    color: dark ? Colors.white.withValues(alpha: 0.50) : Colors.black.withValues(alpha: 0.22),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                              ),
                            ),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                // Real-time dynamic 3D blue recliner stack inside glowing golden oval ring!
                                _DynamicReclinerStage(
                                  count: selectedSeats.length,
                                  dark: dark,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  flex: 4,
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text('Selected Seats', style: TextStyle(color: inkSubtle, fontSize: 10, fontWeight: FontWeight.w600)),
                                      const SizedBox(height: 1),
                                      AnimatedSwitcher(
                                        duration: const Duration(milliseconds: 180),
                                        child: Text(
                                          selectedSeats.isEmpty
                                              ? 'Tap seats'
                                              : selectedSeats.map((s) => s.seatCode).join(', '),
                                          key: ValueKey(selectedSeats.map((s) => s.seatCode).join(',')),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(color: ink, fontSize: 14.5, fontWeight: FontWeight.w800, letterSpacing: -0.2),
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: dark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.05),
                                          borderRadius: BorderRadius.circular(999),
                                          border: Border.all(color: dividerCol),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.event_seat_rounded, size: 10, color: inkMuted),
                                            const SizedBox(width: 3),
                                            Text(
                                              '${selectedSeats.length} ${selectedSeats.length == 1 ? 'Seat' : 'Seats'}',
                                              style: TextStyle(color: ink, fontSize: 9.5, fontWeight: FontWeight.w700),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                                Container(
                                  width: 1,
                                  height: 44,
                                  margin: const EdgeInsets.symmetric(horizontal: 8),
                                  color: dividerCol,
                                ),

                                Expanded(
                                  flex: 4,
                                  child: GestureDetector(
                                    onTap: selectedSeats.isEmpty
                                        ? null
                                        : () => setState(() => _breakdownExpanded = !_breakdownExpanded),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text('Total Price', style: TextStyle(color: inkSubtle, fontSize: 10, fontWeight: FontWeight.w600)),
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                selectedSeats.isEmpty
                                                    ? '₹0'
                                                    : CurrencyFormatter.formatPaise(pricing.totalPaise),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(color: ink, fontSize: 16.5, fontWeight: FontWeight.w900, letterSpacing: -0.3),
                                              ),
                                            ),
                                            const SizedBox(width: 4),
                                            Icon(
                                              Icons.info_outline_rounded,
                                              size: 13.5,
                                              color: selectedSeats.isEmpty ? inkSubtle.withValues(alpha: 0.45) : inkMuted,
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        if (pricing.hasDiscount)
                                          Wrap(
                                            crossAxisAlignment: WrapCrossAlignment.center,
                                            spacing: 4,
                                            children: [
                                              Text(
                                                CurrencyFormatter.formatPaise(pricing.originalSubtotalPaise + pricing.convenienceFeePaise + pricing.taxPaise),
                                                style: TextStyle(color: inkSubtle, fontSize: 9.5, decoration: TextDecoration.lineThrough),
                                              ),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFF10B981).withValues(alpha: dark ? 0.18 : 0.14),
                                                  borderRadius: BorderRadius.circular(999),
                                                  border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.6)),
                                                ),
                                                child: Text(
                                                  '${pricing.discountPercent}% OFF',
                                                  style: TextStyle(
                                                    color: dark ? const Color(0xFF6EE7B7) : const Color(0xFF047857),
                                                    fontSize: 8.5,
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          )
                                        else
                                          Text(
                                            '3+ seats: 25% off',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: dark ? const Color(0xFF6EE7B7) : const Color(0xFF047857),
                                              fontSize: 9,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),

                                const SizedBox(width: 6),

                                // Champagne-Gold "Proceed to Pay →" CTA
                                LiquidTap(
                                  scaleDown: 0.94,
                                  onTap: selectedSeats.isEmpty || _isHoldingSeats ? null : _proceedToBooking,
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 220),
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(999),
                                      gradient: selectedSeats.isEmpty
                                          ? LinearGradient(
                                              colors: dark
                                                  ? [Colors.white.withValues(alpha: 0.10), Colors.white.withValues(alpha: 0.06)]
                                                  : [Colors.black.withValues(alpha: 0.08), Colors.black.withValues(alpha: 0.05)],
                                            )
                                          : const LinearGradient(
                                              begin: Alignment.topLeft,
                                              end: Alignment.bottomRight,
                                              colors: [Color(0xFFFAD989), Color(0xFFECA843)],
                                            ),
                                      boxShadow: selectedSeats.isEmpty
                                          ? null
                                          : [
                                              BoxShadow(
                                                color: const Color(0xFFF3BA54).withValues(alpha: dark ? 0.45 : 0.35),
                                                blurRadius: 18,
                                                offset: const Offset(0, 4),
                                              ),
                                            ],
                                    ),
                                    child: _isHoldingSeats
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF1A1204)),
                                          )
                                        : Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                'Proceed\nto Pay',
                                                textAlign: TextAlign.center,
                                                style: TextStyle(
                                                  color: selectedSeats.isEmpty ? inkSubtle : const Color(0xFF1A1204),
                                                  fontSize: 11,
                                                  height: 1.1,
                                                  fontWeight: FontWeight.w900,
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                              Icon(
                                                Icons.arrow_forward_rounded,
                                                size: 16,
                                                color: selectedSeats.isEmpty ? inkSubtle : const Color(0xFF1A1204),
                                              ),
                                            ],
                                          ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Morphing fluid expanding action button inside the Upper Seat Control Pill.
/// When active, smoothly expands into the glowing champagne-gold capsule with subtitle;
/// when inactive, compacts smoothly to an icon + short label.
class _MorphingPillOption extends StatelessWidget {
  const _MorphingPillOption({
    required this.active,
    required this.dark,
    required this.ink,
    required this.inkMuted,
    required this.goldAccent,
    required this.icon,
    required this.shortLabel,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.showNewBadge = false,
    this.loading = false,
  });

  final bool active;
  final bool dark;
  final Color ink;
  final Color inkMuted;
  final Color goldAccent;
  final IconData icon;
  final String shortLabel;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool showNewBadge;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: active ? 6 : 2,
      child: LiquidTap(
        scaleDown: 0.94,
        onTap: onTap,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutQuart,
              width: double.infinity,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              padding: EdgeInsets.symmetric(
                horizontal: active ? 10 : 4,
                vertical: active ? 7 : 4,
              ),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(999),
                gradient: active
                    ? LinearGradient(
                        colors: dark
                            ? const [Color(0x3DF3C66E), Color(0x1CF3C66E)]
                            : const [Color(0x55F9D687), Color(0x2BF4BC4F)],
                      )
                    : null,
                border: active ? Border.all(color: goldAccent, width: 1.25) : null,
                boxShadow: active
                    ? [
                        BoxShadow(
                          color: const Color(0xFFF3C66E).withValues(alpha: dark ? 0.36 : 0.28),
                          blurRadius: 14,
                        ),
                      ]
                    : null,
              ),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: active
                    ? Row(
                        key: ValueKey('active-$title'),
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (loading)
                            SizedBox(
                              width: 15,
                              height: 15,
                              child: CircularProgressIndicator(strokeWidth: 1.8, color: goldAccent),
                            )
                          else
                            Icon(icon, color: goldAccent, size: 17),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: ink, fontSize: 11.5, fontWeight: FontWeight.w800),
                                ),
                                Text(
                                  subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: inkMuted, fontSize: 8.5, fontWeight: FontWeight.w500),
                                ),
                              ],
                            ),
                          ),
                        ],
                      )
                    : Column(
                        key: ValueKey('compact-$shortLabel'),
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(icon, color: ink, size: 17),
                          const SizedBox(height: 1),
                          Text(
                            shortLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: inkMuted, fontSize: 8.2, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
              ),
            ),
            if (showNewBadge && active)
              Positioned(
                top: -11,
                right: 10,
                child: IgnorePointer(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFFFDE08D), Color(0xFFF1B84B)]),
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: [
                        BoxShadow(color: const Color(0xFFF5BE58).withValues(alpha: 0.7), blurRadius: 8),
                      ],
                    ),
                    child: const Text(
                      'New',
                      style: TextStyle(color: Color(0xFF1B1406), fontSize: 8, fontWeight: FontWeight.w900),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _VRule extends StatelessWidget {
  const _VRule(this.color);
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 28, margin: const EdgeInsets.symmetric(horizontal: 2), color: color);
  }
}

class _MiniLegendRow extends StatelessWidget {
  const _MiniLegendRow(this.color, this.label, this.textColor);
  final Color color;
  final String label;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 7, height: 7, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(color: textColor, fontSize: 8.2, fontWeight: FontWeight.w600)),
      ],
    );
  }
}

class _CamPill extends StatelessWidget {
  const _CamPill({
    required this.label,
    required this.active,
    required this.dark,
    required this.onTap,
    this.accent,
  });

  final String label;
  final bool active;
  final bool dark;
  final VoidCallback onTap;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final activeBg = dark ? Colors.white : const Color(0xFF0E0E12);
    final activeFg = dark ? Colors.black : Colors.white;
    final inactiveFg = accent ?? (dark ? Colors.white70 : const Color(0xFF3E3E48));

    return LiquidTap(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active ? activeBg : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: active ? activeFg : inactiveFg,
          ),
        ),
      ),
    );
  }
}

class _PriceLine extends StatelessWidget {
  const _PriceLine(this.label, this.value, {required this.dark, this.accent, this.bold = false});
  final String label;
  final String value;
  final bool dark;
  final Color? accent;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final primary = dark ? Colors.white : const Color(0xFF0E0E12);
    final muted = dark ? Colors.white70 : const Color(0xFF565664);
    final gold = dark ? const Color(0xFFF7CF79) : const Color(0xFFB57C14);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: bold ? primary : muted, fontSize: bold ? 13.5 : 12, fontWeight: bold ? FontWeight.w800 : FontWeight.w500)),
          Text(value, style: TextStyle(color: accent ?? (bold ? gold : primary), fontSize: bold ? 14.5 : 12.5, fontWeight: bold ? FontWeight.w900 : FontWeight.w700)),
        ],
      ),
    );
  }
}

class _LegendDetailChip extends StatelessWidget {
  const _LegendDetailChip(this.color, this.title, this.subtitle);
  final Color color;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 150,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: context.elevBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.borderCol),
      ),
      child: Row(
        children: [
          Container(width: 14, height: 14, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4))),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(color: context.ink, fontSize: 12, fontWeight: FontWeight.w700)),
                Text(subtitle, style: TextStyle(color: context.mutedText, fontSize: 9.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TierPriceRow extends StatelessWidget {
  const _TierPriceRow(this.name, this.price, this.note);
  final String name;
  final String price;
  final String note;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: TextStyle(color: context.ink, fontSize: 12.5, fontWeight: FontWeight.w700)),
                Text(note, style: TextStyle(color: context.mutedText, fontSize: 10.5)),
              ],
            ),
          ),
          Text(
            price,
            style: TextStyle(
              color: context.isDark ? const Color(0xFFF3C66E) : const Color(0xFFB57C14),
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

/// Real-time dynamic 3D blue recliner showcase inside a crisp glowing champagne-gold oval ring!
/// Dynamically renders 0 (empty glowing ring), 1, 2, 3, or 3 + (+N) glossy stitched 3D chairs
/// as the user selects or deselects seats in real time — spotless on BOTH Light & Dark glass!
class _DynamicReclinerStage extends StatelessWidget {
  const _DynamicReclinerStage({required this.count, required this.dark});

  final int count;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final visibleChairs = count == 0 ? 0 : (count > 3 ? 3 : count);
    final extra = count > 3 ? count - 3 : 0;
    final stageWidth = count >= 3 ? 72.0 : (count == 2 ? 64.0 : 56.0);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutQuart,
      width: stageWidth,
      height: 54,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          // Crisp adaptive golden oval rim light ring drawn natively (ZERO black halo artifact!)
          Positioned(
            left: 2,
            right: 2,
            bottom: 3,
            height: 20,
            child: CustomPaint(
              painter: _GoldHaloRingPainter(
                dark: dark,
                active: count > 0,
              ),
            ),
          ),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            switchInCurve: Curves.elasticOut,
            switchOutCurve: Curves.easeIn,
            transitionBuilder: (child, anim) => ScaleTransition(
              scale: anim,
              child: FadeTransition(opacity: anim, child: child),
            ),
            child: visibleChairs == 0
                ? Icon(
                    Icons.event_seat_outlined,
                    key: const ValueKey('empty'),
                    size: 24,
                    color: (dark ? const Color(0xFFF3C66E) : const Color(0xFFB57C14))
                        .withValues(alpha: 0.65),
                  )
                : SizedBox(
                    key: ValueKey('chairs-$visibleChairs'),
                    width: stageWidth,
                    height: 50,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        for (int i = 0; i < visibleChairs; i++)
                          Positioned(
                            left: _chairOffsetX(i, visibleChairs, stageWidth),
                            bottom: visibleChairs == 3 && i == 1 ? 8 : 5,
                            child: SizedBox(
                              width: visibleChairs == 1
                                  ? 42
                                  : (visibleChairs == 2 ? 36 : 31),
                              height: visibleChairs == 1
                                  ? 42
                                  : (visibleChairs == 2 ? 36 : 31),
                              child: Image.asset(
                                'assets/icons/single_blue_recliner.png',
                                fit: BoxFit.contain,
                                filterQuality: FilterQuality.medium,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
          if (extra > 0)
            Positioned(
              top: 0,
              right: -2,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFDE08D), Color(0xFFF1B84B)],
                  ),
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFF5BE58).withValues(alpha: 0.65),
                      blurRadius: 8,
                    ),
                  ],
                ),
                child: Text(
                  '+$extra',
                  style: const TextStyle(
                    color: Color(0xFF1A1204),
                    fontSize: 8.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  double _chairOffsetX(int index, int total, double stageWidth) {
    if (total == 1) return (stageWidth - 42) / 2;
    if (total == 2) return index == 0 ? 1 : stageWidth - 37;
    // 3 chairs fanned gracefully side-by-side
    return index == 0 ? 0 : (index == 1 ? (stageWidth - 31) / 2 : stageWidth - 31);
  }
}

class _GoldHaloRingPainter extends CustomPainter {
  const _GoldHaloRingPainter({required this.dark, required this.active});

  final bool dark;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(2, 3, size.width - 4, size.height - 6);

    if (active) {
      // Soft outer radiant gold glow aura (clean, zero murky dark shadow!)
      final glowPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.0
        ..color = (dark ? const Color(0xFFF5C469) : const Color(0xFFD99E30))
            .withValues(alpha: dark ? 0.32 : 0.24)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.5);
      canvas.drawOval(rect, glowPaint);
    }

    // Crisp luminous champagne-gold elliptical ring line
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = active ? 1.6 : 1.1
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          (dark ? const Color(0xFFF3C66E) : const Color(0xFFC48B22)).withValues(alpha: active ? 0.45 : 0.28),
          (dark ? const Color(0xFFFCE29B) : const Color(0xFFE0A73A)).withValues(alpha: active ? 0.98 : 0.55),
          (dark ? const Color(0xFFF3C66E) : const Color(0xFFC48B22)).withValues(alpha: active ? 0.45 : 0.28),
        ],
      ).createShader(rect);
    canvas.drawOval(rect, ringPaint);
  }

  @override
  bool shouldRepaint(covariant _GoldHaloRingPainter old) =>
      old.dark != dark || old.active != active;
}
