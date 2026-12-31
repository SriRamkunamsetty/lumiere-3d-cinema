import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../config/app_config.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../shared/models/cinema_models.dart';
import '../../../shared/providers/app_providers.dart';
import '../../../shared/services/local_cinema_server.dart';
import '../../seat_selection/presentation/accessible_seat_map_view.dart';

/// Signature immersive 3D auditorium screen powered by Three.js + Blender GLB.
/// Serves `assets/cinema3d/` directly from an embedded loopback HTTP server so it
/// ALWAYS loads cleanly on any phone with ZERO USB cable or Wi-Fi dependency!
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
  bool _pageLoading = true;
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
    _initEmbeddedWebView();
    _loadRealtimeInventory();
  }

  Future<void> _initEmbeddedWebView() async {
    try {
      final baseUrl = await LocalCinemaServer.instance.ensureStarted();
      final hallName = widget.showtime?.hall.name ?? 'Audi 1 — Grand Premiere';
      final trailerUrl = widget.movie?.primaryTrailer?.videoUrl;

      final uri = Uri.parse(baseUrl).replace(
        queryParameters: {
          'embed': '1',
          'hall': hallName,
          if (trailerUrl != null && trailerUrl.isNotEmpty) 'trailer': trailerUrl,
        },
      );

      final ctrl = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(Colors.black)
        ..addJavaScriptChannel(
          'CinemaBridge',
          onMessageReceived: (msg) => _handleBridgeEvent(msg.message),
        )
        ..setOnConsoleMessage((msg) {
          if (msg.level == JavaScriptLogLevel.error) {
            debugPrint('[Cinema3D JS ERROR] ${msg.message}');
          }
        })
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
    } catch (_) {}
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
        _selectedBySeatId.remove(seatId);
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
    final quality = ref.read(graphicsQualityProvider);
    _sendToThreeJs('loadCinema', {
      'hallName': widget.showtime?.hall.name ?? 'Audi 1 — Grand Premiere',
      'movieTitle': widget.movie?.title,
      'trailerUrl': widget.movie?.primaryTrailer?.videoUrl,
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
        case 'onError':
          if (data is Map && mounted) {
            setState(() => _webError = data['message']?.toString());
          }
      }
    } catch (_) {}
  }

  Future<void> _proceedToBooking() async {
    final show = widget.showtime;
    final repo = ref.read(cinemaRepositoryProvider);

    if (show == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please pick a showtime first.')),
      );
      return;
    }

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
    _seatChannel?.unsubscribe();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selectedSeats = _selectedBySeatId.values.toList()
      ..sort((a, b) => a.seatCode.compareTo(b.seatCode));

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.movie?.title ?? '3D Auditorium',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white),
            ),
            Text(
              widget.showtime?.hall.name ?? 'Audi 1 — Grand Premiere',
              style: const TextStyle(fontSize: 11.5, color: Color(0xFFD4AF66)),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: _showAccessible2D ? '3D Hall View' : '2D Seat Map',
            icon: Icon(_showAccessible2D ? Icons.view_in_ar_rounded : Icons.grid_view_rounded, color: Colors.white),
            onPressed: () => setState(() => _showAccessible2D = !_showAccessible2D),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _showAccessible2D
                ? AccessibleSeatMapView(
                    seats: _seats,
                    selectedSeatIds: _selectedBySeatId.keys.toSet(),
                    onToggleSeat: (seat) {
                      setState(() {
                        if (_selectedBySeatId.containsKey(seat.seatId)) {
                          _selectedBySeatId.remove(seat.seatId);
                        } else {
                          _selectedBySeatId[seat.seatId] = seat;
                        }
                      });
                    },
                  )
                : Stack(
                    children: [
                      if (_webCtrl != null) WebViewWidget(controller: _webCtrl!),
                      if (_pageLoading && _webError == null)
                        const Positioned.fill(
                          child: ColoredBox(
                            color: Colors.black,
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CircularProgressIndicator(color: Colors.white),
                                  SizedBox(height: 14),
                                  Text(
                                    'Entering 3D Auditorium…',
                                    style: TextStyle(color: Colors.white70, fontSize: 13),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      if (_webError != null)
                        Positioned.fill(
                          child: ColoredBox(
                            color: Colors.black,
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.error_outline_rounded, color: Colors.white70, size: 42),
                                    const SizedBox(height: 12),
                                    const Text(
                                      'Could not initialize 3D Hall',
                                      style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(_webError!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white60, fontSize: 12)),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (_sceneReady)
                        Positioned(
                          left: 12,
                          right: 12,
                          top: 10,
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                _CamChip('Overview', _cameraMode == 'overview', () => _sendToThreeJs('setCameraMode', {'mode': 'overview'})),
                                _CamChip('Front', _cameraMode == 'front', () => _sendToThreeJs('setCameraMode', {'mode': 'front'})),
                                _CamChip('View From Seat', _cameraMode == 'screen_view', () {
                                  if (selectedSeats.isNotEmpty) {
                                    _sendToThreeJs('focusSeat', {'meshName': selectedSeats.first.meshName, 'screenView': true});
                                  }
                                }),
                                _CamChip('Best Seats', false, () => _sendToThreeJs('recommendBestSeats')),
                                _CamChip(_trailerPlaying ? 'Pause' : 'Play', false, () => _sendToThreeJs(_trailerPlaying ? 'pauseTrailer' : 'playTrailer')),
                                _CamChip(_trailerMuted ? 'Unmute' : 'Mute', false, () => _sendToThreeJs('setMuted', {'muted': !_trailerMuted})),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
          ),

          // Crisp Black/White Bottom Booking Sheet
          Container(
            decoration: const BoxDecoration(
              color: Color(0xFF111114),
              border: Border(top: BorderSide(color: Color(0xFF26262C))),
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
                                  ? 'Tap sofa seats inside the 3D hall'
                                  : '${selectedSeats.length} seat(s): ${selectedSeats.map((s) => s.seatCode).join(", ")}',
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              selectedSeats.isEmpty
                                  ? 'Pinch to zoom • Drag to orbit • Tap seat'
                                  : CurrencyFormatter.formatPaise(_subtotalPaise),
                              style: const TextStyle(fontSize: 12, color: Color(0xFFD4AF66), fontWeight: FontWeight.w600),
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
                          child: const Text('Clear', style: TextStyle(color: Colors.white70)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: selectedSeats.isEmpty ? const Color(0xFF26262C) : Colors.white,
                        foregroundColor: selectedSeats.isEmpty ? Colors.white38 : Colors.black,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                      ),
                      onPressed: selectedSeats.isEmpty || _isHoldingSeats ? null : _proceedToBooking,
                      child: _isHoldingSeats
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : Text(
                              selectedSeats.isEmpty
                                  ? 'Select seats to continue'
                                  : 'Book Tickets  ${CurrencyFormatter.formatPaise(_subtotalPaise)}',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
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
  const _CamChip(this.label, this.active, this.onTap);
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: active ? Colors.white : Colors.black.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: active ? Colors.white : const Color(0xFF3A3A44)),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: active ? Colors.black : Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}
