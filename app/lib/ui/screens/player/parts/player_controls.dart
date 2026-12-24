// ignore_for_file: invalid_use_of_protected_member
part of '../player_screen.dart';

extension _PlayerControls on _PlayerScreenState {
  // Mobile Controls Overlay: Clean Stack with Zero Collision & Netflix Vignettes
  Widget _buildMobileControlsOverlay() {
    final curIdx = _currentEpisodeList.indexWhere((e) => e.slug == _currentEpisode.slug);
    final hasNext = curIdx != -1 && curIdx + 1 < _currentEpisodeList.length;
    final nextEp = hasNext ? _currentEpisodeList[curIdx + 1] : null;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        setState(() {
          _showControls = false;
        });
        _controlsTimer?.cancel();
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Top Vignette Gradient
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 120,
            child: IgnorePointer(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xCC000000),
                      Color(0x80000000),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),

          // 2. Bottom Vignette Gradient
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            height: 140,
            child: IgnorePointer(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      Color(0xEE000000),
                      Color(0x99000000),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),

          // 3. Top Bar: Header, Player Source & Actions
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    // Glass Back Button
                    InkWell(
                      onTap: _handleExitPlayer,
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.5),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white24, width: 0.8),
                        ),
                        child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.movie.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14.5,
                              fontWeight: FontWeight.bold,
                              shadows: [Shadow(color: Colors.black, blurRadius: 4)],
                            ),
                          ),
                          if (_currentEpisodeList.length > 1 || _currentEpisode.name.isNotEmpty)
                            Text(
                              _currentEpisode.name.toLowerCase().startsWith('tập')
                                  ? _currentEpisode.name
                                  : 'Tập ${_currentEpisode.name}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.primaryLight,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                shadows: [Shadow(color: Colors.black, blurRadius: 4)],
                              ),
                            ),
                        ],
                      ),
                    ),

                    // Server Source Switcher Pill with Real Latency Ping
                    if (widget.movie.episodes.length > 1) ...[
                      Builder(
                        builder: (pillCtx) {
                          return InkWell(
                            onTap: () => _showServerSelectionPopover(pillCtx),
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.6),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: _getServerLatencyColor(_serverLatencies[_selectedServerIndex]),
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      color: _getServerLatencyColor(_serverLatencies[_selectedServerIndex]),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    _getServerLatencyText(_serverLatencies[_selectedServerIndex], _pingingServers.contains(_selectedServerIndex)),
                                    style: TextStyle(
                                      color: _getServerLatencyColor(_serverLatencies[_selectedServerIndex]),
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(maxWidth: 105),
                                    child: Text(
                                      widget.movie.episodes[_selectedServerIndex].serverName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 2),
                                  const Icon(Icons.arrow_drop_down_rounded, color: Colors.white70, size: 18),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(width: 4),
                    ],

                    // Netflix/YouTube Settings button (Popover)
                    Builder(
                      builder: (settingCtx) {
                        return IconButton(
                          icon: const Icon(Icons.tune_rounded, color: Colors.white, size: 20),
                          tooltip: 'Cài đặt phát & Chất lượng',
                          onPressed: () => _showSettingsPopover(settingCtx),
                        );
                      },
                    ),

                    // Lock screen button
                    IconButton(
                      icon: Icon(_isLocked ? Icons.lock_rounded : Icons.lock_open_rounded, color: Colors.white, size: 20),
                      tooltip: _isLocked ? 'Mở khóa' : 'Khóa màn hình',
                      onPressed: () {
                        setState(() => _isLocked = !_isLocked);
                        _showHudToast(_isLocked ? 'Đã khóa màn hình' : 'Đã mở khóa màn hình');
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),

          // 4. Center: Playback Controls (Replay 10s, Play/Pause, Forward 10s)
          if (!_isLocked)
            Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Rewind 10s
                  InkWell(
                    onTap: _onDoubleTapLeft,
                    borderRadius: BorderRadius.circular(30),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.35),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.replay_10_rounded, color: Colors.white, size: 36),
                    ),
                  ),
                  const SizedBox(width: 32),

                  // Center Play/Pause 68px glass circular button
                  InkWell(
                    onTap: _togglePlayPause,
                    borderRadius: BorderRadius.circular(36),
                    child: Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.65),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white30, width: 1.5),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.5),
                            blurRadius: 12,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: Icon(
                        _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 42,
                      ),
                    ),
                  ),
                  const SizedBox(width: 32),

                  // Forward 10s
                  InkWell(
                    onTap: _onDoubleTapRight,
                    borderRadius: BorderRadius.circular(30),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.35),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.forward_10_rounded, color: Colors.white, size: 36),
                    ),
                  ),
                ],
              ),
            )
          else
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.75),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.lock_rounded, color: Colors.white70, size: 16),
                    SizedBox(width: 8),
                    Text(
                      'Màn hình đang khóa (Chạm biểu tượng khóa để mở)',
                      style: TextStyle(color: Colors.white, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ),

          // 5. Floating Skip Intro Button (Netflix Style: directly above progress bar on the right)
          if (!_isLocked && _currentEpisodeList.length > 1 && _enableSkipIntro && _currentPosition <= 120)
            Positioned(
              bottom: 84,
              right: 20,
              child: InkWell(
                onTap: _skipIntro,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.6),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.fast_forward_rounded, color: Colors.white, size: 16),
                      SizedBox(width: 6),
                      Text(
                        'Bỏ qua mở đầu',
                        style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // 6. Bottom Bar: Scrubber + Time + Drawer + Quality + Aspect Ratio + Speed (Chuẩn Netflix)
          if (!_isLocked)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Red Scrubber Slider
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          thumbColor: AppColors.primary,
                          activeTrackColor: AppColors.primary,
                          inactiveTrackColor: Colors.white24,
                          trackHeight: 3.5,
                          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6.5),
                          overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                        ),
                        child: Slider(
                          value: _currentPosition.clamp(0.0, _totalDuration > 0 ? _totalDuration : 1.0),
                          min: 0.0,
                          max: _totalDuration > 0 ? _totalDuration : 1.0,
                          onChangeStart: (_) {
                            _isDraggingSlider = true;
                          },
                          onChanged: (val) {
                            setState(() {
                              _currentPosition = val;
                            });
                          },
                          onChangeEnd: (val) {
                            _isDraggingSlider = false;
                            _seekTo(val);
                            _resetControlsTimer();
                          },
                        ),
                      ),

                      // Bottom actions row: Responsive theo chiều rộng màn hình
                      Builder(builder: (context) {
                        final screenWidth = MediaQuery.of(context).size.width;
                        final isCompact = screenWidth < 650;

                        return Row(
                          children: [
                            Text(
                              '${_formatDuration(_currentPosition)} / ${_formatDuration(_totalDuration)}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                shadows: [Shadow(color: Colors.black, blurRadius: 4)],
                              ),
                            ),
                            const Spacer(),

                            // Volume / Mute button (chỉ hiện khi đủ chỗ trên màn ngang)
                            if (!isCompact) ...[
                              IconButton(
                                iconSize: 20,
                                padding: const EdgeInsets.symmetric(horizontal: 3),
                                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                                icon: Icon(
                                  _isMuted || _volume == 0
                                      ? Icons.volume_off_rounded
                                      : (_volume < 0.5 ? Icons.volume_down_rounded : Icons.volume_up_rounded),
                                  color: Colors.white,
                                ),
                                tooltip: 'Chỉnh âm lượng',
                                onPressed: _toggleMute,
                              ),
                              const SizedBox(width: 4),
                            ],

                            // Next Episode Quick Button (Bottom Bar Shortcut)
                            if (hasNext) ...[
                              IconButton(
                                iconSize: 22,
                                padding: const EdgeInsets.symmetric(horizontal: 2),
                                constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                                icon: const Icon(Icons.skip_next_rounded, color: Colors.white),
                                tooltip: 'Tập tiếp: ${nextEp!.name} (Phím N)',
                                onPressed: _playNextEpisode,
                              ),
                              const SizedBox(width: 4),
                            ],

                            // Series Episodes Drawer Toggle Button (Only for multi-episode series)
                            if (_currentEpisodeList.length > 1) ...[
                              InkWell(
                                onTap: _toggleEpisodeDrawer,
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: _showEpisodeDrawer
                                        ? AppColors.primary
                                        : Colors.white.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.video_library_rounded, color: Colors.white, size: 14),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Tập (${_currentEpisodeList.length})',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],

                            // Trên màn hình rộng: hiển thị các nút tắt tiện lợi (1080p, 16:9, Tốc độ)
                            if (!isCompact) ...[
                              if (_isWebMode) ...[
                                // Quality badge button
                                InkWell(
                                  onTap: _cycleQuality,
                                  borderRadius: BorderRadius.circular(8),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3.5),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      _selectedQuality == 'Tự động' ? 'Auto' : _selectedQuality.split(' ').first,
                                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                              ],
                              // Aspect ratio toggle button (Fit vs Fill vs Zoom)
                              InkWell(
                                onTap: _toggleAspectRatio,
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3.5),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    _aspectRatioLabel,
                                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),

                              // Speed badge button
                              InkWell(
                                onTap: _cycleSpeed,
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3.5),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    '${_currentSpeed}x',
                                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                            ],
                          ],
                        );
                      }),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
