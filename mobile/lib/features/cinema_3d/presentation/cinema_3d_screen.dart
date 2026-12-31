import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../config/app_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../shared/models/cinema_models.dart';
import '../../../shared/providers/app_providers.dart';
import '../../seat_selection/presentation/accessible_seat_map_view.dart';

/// Signature immersive 3D auditorium screen powered by Three.js inside WebView.
/// Syncs seat selections & availability bidirectionally with Supabase Realtime.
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

  bool _sceneReady = false;
  bool _showAccessible2D = false;
  bool _isHoldingSeats = false;
  bool _trailerPlaying = true;
  bool _trailerMuted = true;
  String _cameraMode = 'overview';
  String? _webError;

  List<ShowSeat> _seats = const [];
  final Map<String, ShowSeat> _selectedBySeatId = {};

  int get _subtotalPaise =>
      _selectedBySeatId.values.fold(0, (sum, s) => sum + s.pricePaise);

  @override
  void initState() {
    super.initState();
    _initWebView();
    _loadRealtimeInventory();
  }

  void _initWebView() {
    final base = Uri.parse(AppConfig.cinema3dBaseUrl);
    final trailerUrl = widget.movie?.primaryTrailer?.videoUrl;
    final hallName = widget.showtime?.hall.name ?? 'Audi 1 — Grand Premiere';
    final uri = base.replace(
      queryParameters: {
        'embed': '1',
        'hall': hallName,
        if (trailerUrl != null && trailerUrl.isNotEmpty) 'trailer': trailerUrl,
      },
    );

    final ctrl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(AppColors.obsidian)
      ..addJavaScriptChannel(
        'CinemaBridge',
        onMessageReceived: (msg) => _handleBridgeEvent(msg.message),
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onWebResourceError: (err) {
            if (mounted) {
              setState(() => _webError = err.description);
            }
          },
          onPageFinished: (_) => _pushInitialCinemaConfig(),
        ),
      )
      ..loadRequest(uri);
    _webCtrl = ctrl;
  }

  Future<void> _loadRealtimeInventory() async {
    final show = widget.showtime;
    if (show == null) return;
    final repo = ref.read(cinemaRepositoryProvider);
    if (!repo.isConfigured) return;

    try {
      final fetched = await repo.fetchShowSeats(show.id);
      if (!mounted) return;
      setState(() => _seats = fetched);
      _pushSeatStatesTo3D();

      _seatChannel = repo.subscribeToShowSeats(
        showId: show.id,
        onChange: _handleRealtimeSeatUpdate,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Seat inventory sync failed: $e')),
        );
      }
    }
  }

  void _handleRealtimeSeatUpdate(Map<String, dynamic> row) {
    final seatId = row['seat_id']?.toString();
    if (seatId == null) return;
    final newStatusStr = row['status']?.toString() ?? 'available';
    final newStatus = switch (newStatusStr) {
      'held' => SeatStatus.held,
      'booked' => SeatStatus.booked,
      'unavailable' => SeatStatus.unavailable,
      _ => SeatStatus.available,
    };
    final heldBy = row['held_by']?.toString();
    final currentUid = ref.read(cinemaRepositoryProvider).currentUserId;

    setState(() {
      _seats = _seats.map((s) {
        if (s.seatId != seatId) return s;
        return s.copyWith(status: newStatus, heldBy: heldBy);
      }).toList();

      final wasSelected = _selectedBySeatId.containsKey(seatId);
      if (wasSelected && newStatus != SeatStatus.available && heldBy != currentUid) {
        final removed = _selectedBySeatId.remove(seatId);
        if (removed != null && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Seat ${removed.seatCode} was just taken by another guest.')),
          );
        }
      }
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
    _sendToThreeJs('loadCinema', {
      'hallName': widget.showtime?.hall.name ?? 'Audi 1 — Grand Premiere',
      'movieTitle': widget.movie?.title,
      'trailerUrl': widget.movie?.primaryTrailer?.videoUrl,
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
          setState(() {
            _sceneReady = true;
            _webError = null;
          });
          _pushSeatStatesTo3D();
        case 'onSeatSelected':
          if (data is Map) {
            final seatId = data['seatId']?.toString() ?? '';
            final matched = _seats.where((s) => s.seatId == seatId).firstOrNull;
            final seatObj = matched ??
                ShowSeat(
                  showSeatId: seatId,
                  seatId: seatId,
                  seatCode: (data['seatCode'] ?? '').toString(),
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
            setState(() => _selectedBySeatId[seatObj.seatId] = seatObj);
          }
        case 'onSeatDeselected':
          if (data is Map) {
            setState(() => _selectedBySeatId.remove(data['seatId']?.toString()));
          }
        case 'onCameraModeChanged':
          if (data is Map) {
            setState(() => _cameraMode = (data['mode'] ?? 'overview').toString());
          }
        case 'onTrailerState':
          if (data is Map) {
            setState(() {
              _trailerPlaying = data['playing'] == true;
              _trailerMuted = data['muted'] == true;
            });
          }
        case 'onSelectionRejected':
          if (data is Map && mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Seat unavailable (${data['reason'] ?? 'blocked'}).')),
            );
          }
      }
    } catch (_) {
      // Ignore malformed bridge packet
    }
  }

  Future<void> _proceedToBooking() async {
    final show = widget.showtime;
    final repo = ref.read(cinemaRepositoryProvider);

    if (show == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please pick a showtime first to lock seats.')),
      );
      return;
    }

    if (repo.isConfigured && repo.currentUser == null) {
      context.push('/auth');
      return;
    }

    setState(() => _isHoldingSeats = true);
    try {
      final pending = repo.isConfigured
          ? await repo.holdSeats(
              showId: show.id,
              seatIds: _selectedBySeatId.keys.toList(),
            )
          : await repo.holdSeatsLocal(
              showId: show.id,
              seats: _selectedBySeatId.values.toList(),
            );
      if (!mounted) return;
      context.push('/booking-summary', extra: {
        'movie': widget.movie,
        'showtime': show,
        'seats': _selectedBySeatId.values.toList(),
        'pendingBooking': pending,
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not reserve seats: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isHoldingSeats = false);
    }
  }

  void _toggleSeatFrom2D(ShowSeat seat) {
    setState(() {
      if (_selectedBySeatId.containsKey(seat.seatId)) {
        _selectedBySeatId.remove(seat.seatId);
      } else if (_selectedBySeatId.length < AppConfig.maxTicketsPerBooking) {
        _selectedBySeatId[seat.seatId] = seat;
      }
    });
  }

  @override
  void dispose() {
    _seatChannel?.unsubscribe();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selectedSeats = _selectedBySeatId.values.toList()
      ..sort((a, b) => a.seatCode.compareTo(b.seatCode));

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.obsidian,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.movie?.title ?? '3D Auditorium', style: const TextStyle(fontSize: 15.5)),
            Text(
              widget.showtime?.hall.name ?? 'Interactive Blender + Three.js Preview',
              style: const TextStyle(fontSize: 11, color: AppColors.gold),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: _showAccessible2D ? 'Switch to 3D View' : 'Accessible 2D Map',
            icon: Icon(_showAccessible2D ? Icons.view_in_ar_rounded : Icons.grid_view_rounded),
            onPressed: () => setState(() => _showAccessible2D = !_showAccessible2D),
          ),
        ],
      ),
      body: Column(
        children: [
          // 3D WebView or Accessible 2D Map
          Expanded(
            child: _showAccessible2D
                ? AccessibleSeatMapView(
                    seats: _seats,
                    selectedSeatIds: _selectedBySeatId.keys.toSet(),
                    onToggleSeat: _toggleSeatFrom2D,
                  )
                : Stack(
                    children: [
                      if (_webCtrl != null) WebViewWidget(controller: _webCtrl!),
                      if (_webError != null)
                        Positioned.fill(
                          child: ColoredBox(
                            color: AppColors.obsidian,
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.view_in_ar_outlined, size: 48, color: AppColors.goldMuted),
                                    const SizedBox(height: 12),
                                    const Text(
                                      '3D Auditorium Viewer Unavailable',
                                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Start cinema-3d dev server or set CINEMA_3D_URL via --dart-define.\n($_webError)',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                    ),
                                    const SizedBox(height: 16),
                                    OutlinedButton(
                                      onPressed: () => setState(() => _showAccessible2D = true),
                                      child: const Text('Use 2D Seat Map'),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      // Native Flutter Camera & Trailer quick strip
                      if (_sceneReady)
                        Positioned(
                          left: 12,
                          right: 12,
                          top: 10,
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                _CamChip(
                                  label: 'Overview',
                                  active: _cameraMode == 'overview',
                                  onTap: () => _sendToThreeJs('setCameraMode', {'mode': 'overview'}),
                                ),
                                _CamChip(
                                  label: 'Front',
                                  active: _cameraMode == 'front',
                                  onTap: () => _sendToThreeJs('setCameraMode', {'mode': 'front'}),
                                ),
                                _CamChip(
                                  label: 'Screen View',
                                  active: _cameraMode == 'screen_view',
                                  onTap: () {
                                    if (selectedSeats.isNotEmpty) {
                                      _sendToThreeJs('focusSeat', {
                                        'meshName': selectedSeats.first.meshName,
                                        'screenView': true,
                                      });
                                    }
                                  },
                                ),
                                _CamChip(
                                  label: 'Best Seats',
                                  active: false,
                                  onTap: () => _sendToThreeJs('recommendBestSeats'),
                                ),
                                _CamChip(
                                  label: _trailerPlaying ? 'Pause' : 'Play',
                                  active: false,
                                  onTap: () => _sendToThreeJs(_trailerPlaying ? 'pauseTrailer' : 'playTrailer'),
                                ),
                                _CamChip(
                                  label: _trailerMuted ? 'Unmute' : 'Mute',
                                  active: false,
                                  onTap: () => _sendToThreeJs('setMuted', {'muted': !_trailerMuted}),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
          ),

          // Live Synchronised Seat Selection Bottom Sheet
          Container(
            decoration: const BoxDecoration(
              color: AppColors.charcoal,
              border: Border(top: BorderSide(color: AppColors.hairline)),
            ),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              selectedSeats.isEmpty
                                  ? 'Tap seats inside the 3D hall'
                                  : '${selectedSeats.length} seat(s): ${selectedSeats.map((s) => s.seatCode).join(", ")}',
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              selectedSeats.isEmpty
                                  ? 'Pinch to zoom • Drag to orbit • Tap seat to inspect'
                                  : '${selectedSeats.map((s) => s.category.name.toUpperCase()).toSet().join(" / ")}  •  ${CurrencyFormatter.formatPaise(_subtotalPaise)}',
                              style: const TextStyle(fontSize: 11.5, color: AppColors.gold),
                            ),
                          ],
                        ),
                      ),
                      if (selectedSeats.isNotEmpty)
                        TextButton(
                          onPressed: () {
                            setState(() => _selectedBySeatId.clear());
                            _sendToThreeJs('clearSelection');
                          },
                          child: const Text('Clear', style: TextStyle(color: AppColors.textSecondary)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton(
                    onPressed: selectedSeats.isEmpty || _isHoldingSeats ? null : _proceedToBooking,
                    child: _isHoldingSeats
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.textPrimary),
                          )
                        : Text(
                            selectedSeats.isEmpty
                                ? 'SELECT SEATS TO CONTINUE'
                                : 'LOCK SEATS & PAY  ${CurrencyFormatter.formatPaise(_subtotalPaise)}',
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CamChip extends StatelessWidget {
  const _CamChip({required this.label, required this.active, required this.onTap});

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: active
                ? AppColors.burgundy.withValues(alpha: 0.85)
                : AppColors.obsidian.withValues(alpha: 0.78),
            borderRadius: BorderRadius.circular(AppRadii.pill),
            border: Border.all(
              color: active ? AppColors.gold : AppColors.hairline,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: active ? AppColors.textPrimary : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
