import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:popover/popover.dart';
import 'package:video_player/video_player.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../../../core/cache/user_storage.dart';
import '../../../core/models/movie_model.dart';
import '../../../core/network/ping_helper.dart';
import '../../../core/theme/app_colors.dart';
import 'web_player_controller.dart';

part 'parts/player_gestures.dart';
part 'parts/player_popovers.dart';
part 'parts/player_episode_drawer.dart';
part 'parts/player_controls.dart';

enum AspectRatioMode {
  fit169,
  fillScreen,
  zoomCinematic,
}

class PlayerScreen extends StatefulWidget {
  final MovieDetail movie;
  final EpisodeItem episode;
  final List<EpisodeItem> allEpisodes;
  final int initialPositionSeconds;

  const PlayerScreen({
    super.key,
    required this.movie,
    required this.episode,
    required this.allEpisodes,
    this.initialPositionSeconds = 0,
  });

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> with TickerProviderStateMixin {
  late EpisodeItem _currentEpisode;
  VideoPlayerController? _nativeController;
  int _loadGeneration = 0; // bỏ qua lần tải cũ khi đổi tập/máy chủ liên tiếp
  late int _startPosition; // vị trí bắt đầu (giây) của nguồn đang tải
  bool _videoError = false;
  bool _wakelockOn = false; // giữ màn hình sáng khi đang phát
  late String _webPlayerId;
  final GlobalKey _videoPlayerKey = GlobalKey();

  // Multi-source Streaming & Server Management
  late int _selectedServerIndex;
  late List<EpisodeItem> _currentEpisodeList;
  final Map<int, int> _serverLatencies = {};
  final Set<int> _pingingServers = {};

  final bool _isWebMode = kIsWeb;
  bool _isPlaying = true;
  bool _isLocked = false;
  bool _showControls = true;
  bool _isLongPressing2X = false;
  bool _isFullScreen = false;
  double _currentSpeed = 1.0;
  AspectRatioMode _aspectRatioMode = AspectRatioMode.fit169;

  // 2-Finger Pinch to Zoom & Pan Offset
  double _customScale = 1.0;
  double _baseScale = 1.0;
  Offset _customOffset = Offset.zero;
  Offset _lastFocalPoint = Offset.zero;

  String get _aspectRatioLabel {
    if (_customScale > 1.05) {
      return '${(_customScale * 100).round()}%';
    }
    switch (_aspectRatioMode) {
      case AspectRatioMode.fit169:
        return '16:9 Gốc';
      case AspectRatioMode.fillScreen:
        return 'Tràn viền';
      case AspectRatioMode.zoomCinematic:
        return 'Zoom';
    }
  }

  String _selectedQuality = '1080p FHD';
  bool _autoPlayNext = true;
  bool _enableSkipIntro = true;
  double _volume = 1.0;
  bool _isMuted = false;

  double _currentPosition = 0;
  double _totalDuration = 0;
  bool _isDraggingSlider = false;

  // Netflix Episodes slide-in drawer on landscape / TV
  bool _showEpisodeDrawer = false;
  int _drawerChunkIndex = 0;

  // Floating HUD Toast message
  String? _hudToastMessage;
  Timer? _hudToastTimer;

  // Double tap animation states
  bool _showLeftSeekRipple = false;
  bool _showRightSeekRipple = false;
  Timer? _leftRippleTimer;
  Timer? _rightRippleTimer;

  Timer? _controlsTimer;
  Timer? _tickerTimer;
  Timer? _progressSaveTimer;
  final UserStorage _userStorage = UserStorage();
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _currentEpisode = widget.episode;
    _currentPosition = widget.initialPositionSeconds.toDouble();
    _startPosition = widget.initialPositionSeconds;

    // Khởi tạo máy chủ phát hiện tại
    _selectedServerIndex = 0;
    if (widget.movie.episodes.isNotEmpty) {
      final sIdx = widget.movie.episodes.indexWhere(
        (s) => s.serverData.any((e) => e.slug == widget.episode.slug || (e.linkM3u8.isNotEmpty && e.linkM3u8 == widget.episode.linkM3u8)),
      );
      if (sIdx != -1) {
        _selectedServerIndex = sIdx;
      }
      _currentEpisodeList = widget.movie.episodes[_selectedServerIndex].serverData;
    } else {
      _currentEpisodeList = widget.allEpisodes;
    }

    _webPlayerId = 'movix_player_${_currentEpisode.slug}_${DateTime.now().millisecondsSinceEpoch % 100000}';
    _startPlaying();

    // Đo độ trễ thực ms đến tất cả máy chủ phát (KKPhim, VSMov,...)
    _measureAllServerLatencies();

    // Luôn khóa xoay ngang toàn màn hình (Landscape) khi mở Player
    if (!kIsWeb) {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    }

    // Auto calculate initial episode chunk for the drawer
    const chunkSize = 20;
    final curIdx = _currentEpisodeList.indexWhere((e) => e.slug == _currentEpisode.slug);
    if (curIdx >= 0) {
      _drawerChunkIndex = curIdx ~/ chunkSize;
    }

    // Sync position every 500ms (chỉ rebuild UI khi controls đang hiện và giá trị đổi)
    _tickerTimer = Timer.periodic(const Duration(milliseconds: 500), (_) => _syncPlaybackState());

    // Auto save progress every 5 seconds
    _progressSaveTimer = Timer.periodic(const Duration(seconds: 5), (_) => _saveProgress());
  }

  void _showHudToast(String msg) {
    _hudToastTimer?.cancel();
    setState(() => _hudToastMessage = msg);
    _hudToastTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _hudToastMessage = null);
    });
  }

  void _setVolume(double val) {
    setState(() {
      _volume = val.clamp(0.0, 1.0);
      _isMuted = (_volume == 0.0);
    });
    if (_isWebMode) {
      webSetVolume(_webPlayerId, _isMuted ? 0.0 : _volume);
    } else {
      _nativeController?.setVolume(_isMuted ? 0.0 : _volume);
    }
    _showHudToast('Âm lượng: ${(_volume * 100).round()}%');
  }

  void _toggleMute() {
    setState(() {
      _isMuted = !_isMuted;
    });
    if (_isWebMode) {
      webSetVolume(_webPlayerId, _isMuted ? 0.0 : _volume);
    } else {
      _nativeController?.setVolume(_isMuted ? 0.0 : _volume);
    }
    _showHudToast(_isMuted ? 'Đã tắt tiếng' : 'Âm lượng: ${(_volume * 100).round()}%');
  }

  void _startPlaying() {
    if (_isWebMode) {
      webPlay(_webPlayerId);
    } else {
      _initNativePlayer(_currentEpisode.linkM3u8);
    }
    _resetControlsTimer();
  }

  Future<void> _initNativePlayer(String url) async {
    final generation = ++_loadGeneration;
    final startAt = _startPosition;

    // Bỏ tham chiếu ngay để không đọc vị trí từ trình phát cũ trong lúc giải phóng
    final previous = _nativeController;
    _nativeController = null;
    _videoError = false;
    await previous?.dispose();

    if (!mounted || generation != _loadGeneration) return;
    if (url.isEmpty) {
      setState(() => _videoError = true);
      return;
    }

    try {
      final c = VideoPlayerController.networkUrl(
        Uri.parse(url),
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
      );
      _nativeController = c;
      // Máy chủ treo thì báo lỗi thay vì quay vòng mãi
      await c.initialize().timeout(const Duration(seconds: 20));
      if (!mounted || generation != _loadGeneration) return;
      if (startAt > 0 && startAt < c.value.duration.inSeconds) {
        await c.seekTo(Duration(seconds: startAt));
      }
      await c.setVolume(_isMuted ? 0.0 : _volume);
      await c.play();
      await c.setPlaybackSpeed(_currentSpeed);
      if (mounted && generation == _loadGeneration) {
        setState(() {
          _isPlaying = true;
          _totalDuration = c.value.duration.inSeconds.toDouble();
        });
      }
    } catch (e) {
      debugPrint('Native player error: $e');
      if (!mounted || generation != _loadGeneration) return;
      setState(() => _videoError = true);
    }
  }

  void _syncPlaybackState() {
    if (!mounted || _isDraggingSlider) return;

    double pos = _currentPosition;
    double dur = _totalDuration;
    bool playing = _isPlaying;

    if (_isWebMode) {
      pos = webGetCurrentTime(_webPlayerId);
      final webDur = webGetDuration(_webPlayerId);
      if (webDur > 0) dur = webDur;
      playing = webIsPlaying(_webPlayerId);
    } else if (_nativeController != null && _nativeController!.value.hasError) {
      // Lỗi giữa chừng (mất mạng, link hỏng)
      _setWakelock(false);
      if (!_videoError) setState(() => _videoError = true);
      return;
    } else if (_nativeController != null && _nativeController!.value.isInitialized) {
      pos = _nativeController!.value.position.inSeconds.toDouble();
      dur = _nativeController!.value.duration.inSeconds.toDouble();
      playing = _nativeController!.value.isPlaying;
    } else {
      return;
    }

    final changed = pos.round() != _currentPosition.round() ||
        dur.round() != _totalDuration.round() ||
        playing != _isPlaying;

    _currentPosition = pos;
    _totalDuration = dur;
    _isPlaying = playing;
    _setWakelock(playing);

    final finished = _isWebMode
        ? !playing && dur > 0 && pos >= dur - 1
        : _nativeController!.value.isCompleted;
    if (finished && _autoPlayNext) {
      _playNextEpisode(); // tập cuối thì không làm gì
      return;
    }

    if (_showControls && changed) {
      setState(() {});
    }
  }

  void _setWakelock(bool on) {
    if (on == _wakelockOn) return;
    _wakelockOn = on;
    WakelockPlus.toggle(enable: on).catchError((e) => debugPrint('Wakelock: $e'));
  }

  /// Tải lại nguồn hiện tại, tiếp tục từ chỗ đang xem
  void _retryVideo() {
    if (_currentPosition > 0) _startPosition = _currentPosition.round();
    setState(() => _videoError = false);
    _initNativePlayer(_currentEpisode.linkM3u8);
  }

  Widget _buildVideoError() {
    final serverCount = widget.movie.episodes.length;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline_rounded, color: Colors.amberAccent, size: 40),
          const SizedBox(height: 8),
          const Text('Không phát được video này', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            children: [
              ElevatedButton.icon(
                onPressed: _retryVideo,
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Thử lại'),
              ),
              if (serverCount > 1)
                OutlinedButton.icon(
                  onPressed: () => _switchServer((_selectedServerIndex + 1) % serverCount),
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.white),
                  icon: const Icon(Icons.dns_rounded, size: 18),
                  label: const Text('Đổi máy chủ'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  void _saveProgress() {
    final pos = _currentPosition.round();
    final dur = _totalDuration.round();
    if (dur > 0 && pos > 0) {
      _userStorage.saveProgress(
        WatchProgress(
          movieSlug: widget.movie.slug,
          movieName: widget.movie.name,
          posterUrl: widget.movie.fullPosterUrl,
          episodeName: _currentEpisode.name,
          episodeSlug: _currentEpisode.slug,
          positionSeconds: pos,
          durationSeconds: dur,
          updatedAt: DateTime.now(),
        ),
      );
    }
  }

  // --- FULLSCREEN TOGGLE ---
  void _toggleFullScreen() {
    setState(() {
      _isFullScreen = !_isFullScreen;
    });

    if (_isWebMode) {
      webToggleFullscreen();
    } else {
      if (_isFullScreen) {
        SystemChrome.setPreferredOrientations([
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]);
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      } else {
        SystemChrome.setPreferredOrientations([
          DeviceOrientation.portraitUp,
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]);
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      }
    }

    _resetControlsTimer();
    _showHudToast(_isFullScreen ? 'Toàn màn hình' : 'Đã thoát toàn màn hình');
  }

  void _seekRelative(double seconds) {
    if (_isWebMode) {
      webSeekRelative(_webPlayerId, seconds);
      setState(() {
        _currentPosition = (_currentPosition + seconds).clamp(0.0, _totalDuration > 0 ? _totalDuration : 99999.0);
      });
    } else if (_nativeController != null) {
      final target = Duration(seconds: (_currentPosition + seconds).round());
      _nativeController!.seekTo(target);
    }
  }

  void _seekTo(double seconds) {
    if (_isWebMode) {
      webSeekTo(_webPlayerId, seconds);
      setState(() {
        _currentPosition = seconds;
      });
    } else if (_nativeController != null) {
      _nativeController!.seekTo(Duration(seconds: seconds.round()));
    }
  }

  void _setPlaybackSpeed(double speed) {
    if (_isWebMode) {
      webSetSpeed(_webPlayerId, speed);
    } else if (_nativeController != null) {
      _nativeController!.setPlaybackSpeed(speed);
    }
  }

  void _togglePlayPause() {
    if (_isWebMode) {
      final state = webTogglePlay(_webPlayerId);
      setState(() => _isPlaying = state);
    } else if (_nativeController != null) {
      if (_nativeController!.value.isPlaying) {
        _nativeController!.pause();
        setState(() => _isPlaying = false);
      } else {
        _nativeController!.play();
        setState(() => _isPlaying = true);
      }
    }
    _resetControlsTimer();
  }

  void _cycleSpeed() {
    const speeds = [1.0, 1.25, 1.5, 2.0];
    final nextIdx = (speeds.indexOf(_currentSpeed) + 1) % speeds.length;
    final nextSpeed = speeds[nextIdx];
    setState(() {
      _currentSpeed = nextSpeed;
    });
    _setPlaybackSpeed(nextSpeed);
    _showHudToast('Tốc độ: ${nextSpeed}x');
  }

  void _toggleAspectRatio() {
    setState(() {
      _customScale = 1.0;
      _customOffset = Offset.zero;
      switch (_aspectRatioMode) {
        case AspectRatioMode.fit169:
          _aspectRatioMode = AspectRatioMode.fillScreen;
          break;
        case AspectRatioMode.fillScreen:
          _aspectRatioMode = AspectRatioMode.zoomCinematic;
          break;
        case AspectRatioMode.zoomCinematic:
          _aspectRatioMode = AspectRatioMode.fit169;
          break;
      }
    });
    if (_isWebMode) {
      final fitStr = _aspectRatioMode == AspectRatioMode.fillScreen
          ? 'fill'
          : (_aspectRatioMode == AspectRatioMode.zoomCinematic ? 'cover' : 'contain');
      webSetVideoFit(_webPlayerId, fitStr);
    }
    String toast = '';
    switch (_aspectRatioMode) {
      case AspectRatioMode.fit169:
        toast = 'Tỷ lệ: 16:9 Chuẩn';
        break;
      case AspectRatioMode.fillScreen:
        toast = 'Tỷ lệ: Tràn viền (Fill)';
        break;
      case AspectRatioMode.zoomCinematic:
        toast = 'Tỷ lệ: Phóng to (Zoom)';
        break;
    }
    _showHudToast(toast);
  }

  void _cycleQuality() {
    const qualities = ['1080p FHD', '720p HD', '480p SD', 'Tự động'];
    final nextIdx = (qualities.indexOf(_selectedQuality) + 1) % qualities.length;
    setState(() {
      _selectedQuality = qualities[nextIdx];
    });
    if (_isWebMode) {
      int targetHeight = -1;
      if (_selectedQuality.startsWith('1080')) {
        targetHeight = 1080;
      } else if (_selectedQuality.startsWith('720')) {
        targetHeight = 720;
      } else if (_selectedQuality.startsWith('480')) {
        targetHeight = 480;
      }
      webSetQuality(_webPlayerId, targetHeight);
    }
    _showHudToast('Chất lượng: $_selectedQuality');
  }

  void _toggleEpisodeDrawer() {
    if (!_showEpisodeDrawer) {
      const chunkSize = 20;
      final curIdx = _currentEpisodeList.indexWhere((e) => e.slug == _currentEpisode.slug);
      if (curIdx >= 0) {
        _drawerChunkIndex = curIdx ~/ chunkSize;
      }
    }
    setState(() {
      _showEpisodeDrawer = !_showEpisodeDrawer;
    });
  }

  void _skipIntro() {
    if (_currentPosition < 90) {
      _seekTo(90);
      _showHudToast('Đã bỏ qua mở đầu (01:30)');
    } else {
      _seekTo(_currentPosition + 85);
      _showHudToast('Đã bỏ qua (+85s)');
    }
  }

  void _resetControlsTimer() {
    _controlsTimer?.cancel();
    _controlsTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && _isPlaying) {
        setState(() {
          _showControls = false;
        });
      }
    });
  }

  void _switchEpisode(EpisodeItem nextEp) {
    _saveProgress();
    setState(() {
      _currentEpisode = nextEp;
      _webPlayerId = 'movix_player_${nextEp.slug}_${DateTime.now().millisecondsSinceEpoch % 100000}';
      _currentPosition = 0;
      _totalDuration = 0;
      _startPosition = 0;
    });
    _startPlaying();
    _showHudToast('Đang phát: ${nextEp.name}');
  }

  void _playNextEpisode() {
    final curIdx = _currentEpisodeList.indexWhere((e) => e.slug == _currentEpisode.slug);
    if (curIdx != -1 && curIdx + 1 < _currentEpisodeList.length) {
      _switchEpisode(_currentEpisodeList[curIdx + 1]);
    }
  }

  void _playPrevEpisode() {
    final curIdx = _currentEpisodeList.indexWhere((e) => e.slug == _currentEpisode.slug);
    if (curIdx > 0) {
      _switchEpisode(_currentEpisodeList[curIdx - 1]);
    }
  }

  // Multi-source Streaming: Đo độ trễ ping thực tế đến các máy chủ phát (ms)
  Future<void> _measureAllServerLatencies() async {
    if (widget.movie.episodes.isEmpty) return;

    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 3),
        receiveTimeout: const Duration(seconds: 3),
        validateStatus: (status) => status != null && status < 500,
      ),
    );

    for (int i = 0; i < widget.movie.episodes.length; i++) {
      final server = widget.movie.episodes[i];
      if (server.serverData.isEmpty) continue;

      if (mounted) {
        setState(() => _pingingServers.add(i));
      }

      final testUrl = server.serverData.first.linkM3u8.isNotEmpty
          ? server.serverData.first.linkM3u8
          : server.serverData.first.linkEmbed;

      if (testUrl.isEmpty) {
        if (mounted) {
          setState(() {
            _pingingServers.remove(i);
            _serverLatencies[i] = -1;
          });
        }
        continue;
      }

      () async {
        final stopwatch = Stopwatch()..start();
        try {
          final uri = Uri.tryParse(testUrl);
          if (uri != null && uri.host.isNotEmpty && !kIsWeb) {
            final port = uri.port > 0 ? uri.port : (uri.scheme == 'http' ? 80 : 443);
            final socketMs = await pingHostSocket(uri.host, port, const Duration(seconds: 2));
            if (socketMs != null && socketMs > 0) {
              if (mounted) {
                setState(() {
                  _pingingServers.remove(i);
                  _serverLatencies[i] = socketMs;
                });
              }
              return;
            }
          }

          // Fallback hoặc trên web
          await dio.head(testUrl);
          stopwatch.stop();
          final ms = stopwatch.elapsedMilliseconds;
          if (mounted) {
            setState(() {
              _pingingServers.remove(i);
              _serverLatencies[i] = ms;
            });
          }
        } catch (_) {
          try {
            stopwatch.reset();
            stopwatch.start();
            await dio.get(
              testUrl,
              options: Options(headers: {'Range': 'bytes=0-100'}),
            );
            stopwatch.stop();
            final ms = stopwatch.elapsedMilliseconds;
            if (mounted) {
              setState(() {
                _pingingServers.remove(i);
                _serverLatencies[i] = ms;
              });
            }
          } catch (e) {
            if (mounted) {
              setState(() {
                _pingingServers.remove(i);
                _serverLatencies[i] = -1;
              });
            }
          }
        }
      }();
    }
  }

  // Chuyển đổi máy chủ phát ngay lập tức (giữ nguyên vị trí đang xem giây thứ mấy)
  void _switchServer(int newIndex) {
    if (newIndex < 0 || newIndex >= widget.movie.episodes.length) return;
    if (newIndex == _selectedServerIndex) return;

    final targetServer = widget.movie.episodes[newIndex];
    if (targetServer.serverData.isEmpty) {
      _showHudToast('Máy chủ này hiện chưa có tập phim');
      return;
    }

    _saveProgress();

    // Tìm tập phim tương ứng trên server mới
    EpisodeItem? matchedEp;
    final bySlug = targetServer.serverData.where((e) => e.slug == _currentEpisode.slug).toList();
    if (bySlug.isNotEmpty) {
      matchedEp = bySlug.first;
    } else {
      final curCleanName = _currentEpisode.name.replaceAll(RegExp(r'[^0-9]'), '');
      if (curCleanName.isNotEmpty) {
        final byNum = targetServer.serverData.where((e) {
          final sClean = e.name.replaceAll(RegExp(r'[^0-9]'), '');
          return sClean == curCleanName;
        }).toList();
        if (byNum.isNotEmpty) matchedEp = byNum.first;
      }
    }

    if (matchedEp == null) {
      final curIdx = _currentEpisodeList.indexWhere((e) => e.slug == _currentEpisode.slug);
      if (curIdx >= 0 && curIdx < targetServer.serverData.length) {
        matchedEp = targetServer.serverData[curIdx];
      } else {
        matchedEp = targetServer.serverData.first;
      }
    }

    final resumePosition = _currentPosition;

    setState(() {
      _selectedServerIndex = newIndex;
      _currentEpisodeList = targetServer.serverData;
      _currentEpisode = matchedEp!;
      _startPosition = resumePosition.round();
      _webPlayerId = 'movix_player_${matchedEp.slug}_${DateTime.now().millisecondsSinceEpoch % 100000}';
    });

    if (_isWebMode) {
      webPlay(_webPlayerId);
      if (resumePosition > 0) {
        Future.delayed(const Duration(milliseconds: 600), () {
          webSeekTo(_webPlayerId, resumePosition);
        });
      }
    } else {
      _initNativePlayer(_currentEpisode.linkM3u8);
    }

    final ping = _serverLatencies[newIndex];
    final pingStr = (ping != null && ping > 0) ? ' ($ping ms)' : '';
    _showHudToast('Đã đổi sang: ${targetServer.serverName}$pingStr');
  }

  Future<void> _handleExitPlayer() async {
    _saveProgress();
    if (!kIsWeb) {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
      ]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    _saveProgress();
    _progressSaveTimer?.cancel();
    _tickerTimer?.cancel();
    _controlsTimer?.cancel();
    _hudToastTimer?.cancel();
    _leftRippleTimer?.cancel();
    _rightRippleTimer?.cancel();
    _setWakelock(false);
    _nativeController?.dispose();
    _focusNode.dispose();
    if (!kIsWeb) {
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curIdx = _currentEpisodeList.indexWhere((e) => e.slug == _currentEpisode.slug);
    final hasNext = curIdx != -1 && curIdx + 1 < _currentEpisodeList.length;
    final nextEp = hasNext ? _currentEpisodeList[curIdx + 1] : null;

    final showNextEpPrompt = _totalDuration > 60 && (_totalDuration - _currentPosition) <= 90 && hasNext && _autoPlayNext;

    final videoPlayerWidget = KeyedSubtree(
      key: _videoPlayerKey,
      child: Container(
        color: Colors.black,
        width: double.infinity,
        height: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 1. Video Element (Native or Web HLS) with 2-finger pinch & drag-to-reposition
            Positioned.fill(
              child: ClipRect(
                child: Transform(
                  transform: Matrix4.identity()
                    ..translate(_customOffset.dx, _customOffset.dy)
                    ..scale(_customScale),
                  alignment: Alignment.center,
                  child: _isWebMode
                      ? buildHlsVideoView(
                          videoElementId: _webPlayerId,
                          m3u8Url: _currentEpisode.linkM3u8,
                          startPosition: _currentPosition > 0 ? _currentPosition : _startPosition.toDouble(),
                          initialFit: _aspectRatioMode == AspectRatioMode.fillScreen
                              ? 'fill'
                              : (_aspectRatioMode == AspectRatioMode.zoomCinematic ? 'cover' : 'contain'),
                        )
                      : (_nativeController != null && _nativeController!.value.isInitialized
                          ? Center(
                              child: FittedBox(
                                fit: _aspectRatioMode == AspectRatioMode.fillScreen
                                    ? BoxFit.fill
                                    : (_aspectRatioMode == AspectRatioMode.zoomCinematic ? BoxFit.cover : BoxFit.contain),
                                child: SizedBox(
                                  width: _nativeController!.value.size.width > 0
                                      ? _nativeController!.value.size.width
                                      : 16,
                                  height: _nativeController!.value.size.height > 0
                                      ? _nativeController!.value.size.height
                                      : 9,
                                  child: VideoPlayer(_nativeController!),
                                ),
                              ),
                            )
                          : (_videoError
                              ? const SizedBox.shrink()
                              : const Center(child: CircularProgressIndicator(color: AppColors.primary)))),
                ),
              ),
            ),

            // 2. YouTube Touch & 2-Finger Pinch Gesture Layer
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onScaleStart: _onPinchScaleStart,
                onScaleUpdate: _onPinchScaleUpdate,
                onScaleEnd: _onPinchScaleEnd,
                onTap: () {
                  setState(() {
                    _showControls = !_showControls;
                  });
                  if (_showControls) {
                    _resetControlsTimer();
                  } else {
                    _controlsTimer?.cancel();
                  }
                },
                onLongPressStart: (_) => _onLongPressStart(),
                onLongPressEnd: (_) => _onLongPressEnd(),
                onLongPressUp: () => _onLongPressEnd(),
                child: Row(
                  children: [
                    // Double tap left: Rewind 10s
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onDoubleTap: _onDoubleTapLeft,
                        child: Container(color: Colors.transparent),
                      ),
                    ),
                    // Center area: double tap resets custom zoom or cycles fit
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onDoubleTap: () {
                          if (_customScale > 1.05) {
                            _resetPinchZoom();
                          } else {
                            _toggleAspectRatio();
                          }
                        },
                        child: Container(color: Colors.transparent),
                      ),
                    ),
                    // Double tap right: Fast forward 10s
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onDoubleTap: _onDoubleTapRight,
                        child: Container(color: Colors.transparent),
                      ),
                    ),
                  ],
                ),
              ),
            ),

              // 3. YouTube Ripple Left
              if (_showLeftSeekRipple)
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: MediaQuery.of(context).size.width * 0.45,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: const BorderRadius.horizontal(right: Radius.circular(100)),
                    ),
                    child: const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.fast_rewind_rounded, color: Colors.white, size: 36),
                          SizedBox(height: 4),
                          Text('10 giây', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ),
                ),

              // 4. YouTube Ripple Right
              if (_showRightSeekRipple)
                Positioned(
                  right: 0,
                  top: 0,
                  bottom: 0,
                  width: MediaQuery.of(context).size.width * 0.45,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.15),
                      borderRadius: const BorderRadius.horizontal(left: Radius.circular(100)),
                    ),
                    child: const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.fast_forward_rounded, color: Colors.white, size: 36),
                          SizedBox(height: 4),
                          Text('10 giây', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ),
                ),

              // 5. YouTube 2X Speed Indicator
              if (_isLongPressing2X)
                Positioned(
                  top: 16,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.8),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.primary, width: 1.5),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.fast_forward_rounded, color: AppColors.primary, size: 18),
                          SizedBox(width: 6),
                          Text('2X Tốc độ', style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ),
                ),

              // 6. Floating HUD Toast Pill (Replaces giant white bottom SnackBar)
              if (_hudToastMessage != null)
                Positioned(
                  top: 50,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.primary, width: 1),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.35),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                      child: Text(
                        _hudToastMessage!,
                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ),

              // 7. Netflix-Style: Next Episode Floating Prompt
              if (showNextEpPrompt && !_isLocked && nextEp != null)
                Positioned(
                  bottom: _showControls ? 64 : 16,
                  right: 14,
                  child: ElevatedButton.icon(
                    onPressed: _playNextEpisode,
                    icon: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 16),
                    label: Text('Tập tiếp: ${nextEp.name}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      elevation: 4,
                    ),
                  ),
                ),

              // 8. Mobile Controls Overlay (Clean Stack with Zero Collision)
              if (_showControls && !_isLongPressing2X)
                _buildMobileControlsOverlay(),

              // 9. Báo lỗi video, nằm trên cùng để bấm được
              if (_videoError && !_isWebMode) _buildVideoError(),
            ],
          ),
        ),
    );

    // Single Unified Scaffold with PopScope & Keyboard Listener:
    // N: Next episode, P: Prev episode, Space: Play/Pause, ArrowLeft/Right: Seek 10s, M: Mute
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (!didPop) {
          await _handleExitPlayer();
        }
      },
      child: KeyboardListener(
        focusNode: _focusNode,
        autofocus: true,
        onKeyEvent: (KeyEvent event) {
          if (event is KeyDownEvent) {
            if (event.logicalKey == LogicalKeyboardKey.keyN) {
              _playNextEpisode();
            } else if (event.logicalKey == LogicalKeyboardKey.keyP) {
              _playPrevEpisode();
            } else if (event.logicalKey == LogicalKeyboardKey.space) {
              _togglePlayPause();
            } else if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
              _seekRelative(10);
            } else if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
              _seekRelative(-10);
            } else if (event.logicalKey == LogicalKeyboardKey.keyF) {
              _toggleFullScreen();
            } else if (event.logicalKey == LogicalKeyboardKey.keyM) {
              _toggleMute();
            }
          }
        },
        child: Scaffold(
          key: const ValueKey('unified_player_scaffold_cinema'),
          backgroundColor: Colors.black,
          body: Stack(
            fit: StackFit.expand,
            children: [
              // 100% Immersive Full-screen Video Player (Chuẩn rạp phim Netflix)
              Positioned.fill(child: videoPlayerWidget),

              // Slide-in Episode Drawer on demand (for series)
              if (_showEpisodeDrawer && _currentEpisodeList.length > 1)
                _buildEpisodeDrawer(),
            ],
          ),
        ),
      ),
    );
  }
}
