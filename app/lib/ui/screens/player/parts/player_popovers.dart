// ignore_for_file: invalid_use_of_protected_member
part of '../player_screen.dart';

extension _PlayerPopovers on _PlayerScreenState {
  Color _getServerLatencyColor(int? ms) {
    if (ms == null || ms < 0) return Colors.white54;
    if (ms < 150) return const Color(0xFF22C55E); // Green: Cực nhanh (< 150ms)
    if (ms < 350) return const Color(0xFF22C55E); // Green: Rất tốt (< 350ms)
    if (ms < 600) return const Color(0xFFEAB308); // Yellow: Ổn định (< 600ms)
    return const Color(0xFFEF4444); // Red: Chậm (> 600ms)
  }

  String _getServerLatencyText(int? ms, bool isPinging) {
    if (isPinging) return '...';
    if (ms == null) return '-- ms';
    if (ms < 0) return 'Lỗi';
    return '${ms}ms';
  }

  // Multi-source Streaming: Popover menu chọn máy chủ phát gọn gàng & hiện đại (chuẩn YouTube/Netflix)
  void _showServerSelectionPopover(BuildContext anchorContext) {
    final popoverHeight = (widget.movie.episodes.length * 56.0 + 58.0).clamp(150.0, 310.0);

    showPopover(
      context: anchorContext,
      direction: PopoverDirection.bottom,
      width: 295,
      height: popoverHeight,
      style: PopoverStyle(
        backgroundColor: const Color(0xF8151722),
        radius: 14,
        arrowHeight: 6,
        arrowWidth: 12,
        barrierColor: Colors.black.withValues(alpha: 0.15),
        shadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.7),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      bodyBuilder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setPopState) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: AppColors.primaryMuted,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Icon(Icons.dns_rounded, color: AppColors.primary, size: 15),
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'Nguồn phát & Máy chủ',
                            style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(Icons.refresh_rounded, color: Colors.white70, size: 16),
                        tooltip: 'Đo lại độ trễ',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                        onPressed: () {
                          _measureAllServerLatencies();
                          setPopState(() {});
                        },
                      ),
                    ],
                  ),
                  const Divider(color: Colors.white12, height: 12),
                  // Servers List
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      physics: const BouncingScrollPhysics(),
                      itemCount: widget.movie.episodes.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 6),
                      itemBuilder: (context, idx) {
                        final server = widget.movie.episodes[idx];
                        final isSelected = _selectedServerIndex == idx;
                        final isPinging = _pingingServers.contains(idx);
                        final ms = _serverLatencies[idx];
                        final latencyColor = _getServerLatencyColor(ms);

                        String pingText = '';
                        if (isPinging) {
                          pingText = 'Đang đo...';
                        } else if (ms != null && ms >= 0) {
                          pingText = '$ms ms';
                        } else {
                          pingText = 'Kém';
                        }

                        return InkWell(
                          onTap: () {
                            Navigator.pop(ctx);
                            _switchServer(idx);
                          },
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.primaryMuted
                                  : Colors.white.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isSelected ? AppColors.primary : Colors.transparent,
                                width: 1.2,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  isSelected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                                  color: isSelected ? AppColors.primary : Colors.white38,
                                  size: 16,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              server.serverName,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: isSelected ? AppColors.primaryLight : Colors.white,
                                                fontSize: 12.5,
                                                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          if (server.serverName.contains('VSMov'))
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1.5),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFF3B82F6).withValues(alpha: 0.2),
                                                borderRadius: BorderRadius.circular(4),
                                                border: Border.all(color: const Color(0xFF3B82F6), width: 0.6),
                                              ),
                                              child: const Text(
                                                'VSMov',
                                                style: TextStyle(color: Color(0xFF60A5FA), fontSize: 8.5, fontWeight: FontWeight.bold),
                                              ),
                                            )
                                          else
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1.5),
                                              decoration: BoxDecoration(
                                                color: AppColors.primaryMuted,
                                                borderRadius: BorderRadius.circular(4),
                                                border: Border.all(color: AppColors.primary, width: 0.6),
                                              ),
                                              child: const Text(
                                                'KKPhim',
                                                style: TextStyle(color: AppColors.primaryLight, fontSize: 8.5, fontWeight: FontWeight.bold),
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Row(
                                        children: [
                                          if (isPinging)
                                            const SizedBox(
                                              width: 7,
                                              height: 7,
                                              child: CircularProgressIndicator(strokeWidth: 1.2, valueColor: AlwaysStoppedAnimation<Color>(Colors.white70)),
                                            )
                                          else
                                            Container(
                                              width: 6,
                                              height: 6,
                                              decoration: BoxDecoration(color: latencyColor, shape: BoxShape.circle),
                                            ),
                                          const SizedBox(width: 4),
                                          Text(
                                            pingText,
                                            style: TextStyle(color: latencyColor, fontSize: 10.5, fontWeight: FontWeight.w500),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                if (isSelected)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppColors.primary,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: const Text(
                                      'ĐANG PHÁT',
                                      style: TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  String _formatDuration(double seconds) {
    final s = seconds.toInt();
    final mins = s ~/ 60;
    final remSecs = s % 60;
    final hours = mins ~/ 60;
    final remMins = mins % 60;

    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${remMins.toString().padLeft(2, '0')}:${remSecs.toString().padLeft(2, '0')}';
    }
    return '${remMins.toString().padLeft(2, '0')}:${remSecs.toString().padLeft(2, '0')}';
  }

  // Cài đặt trình phát dạng Popover gọn gàng & hiện đại (chuẩn YouTube/Netflix)
  void _showSettingsPopover(BuildContext anchorContext) {
    showPopover(
      context: anchorContext,
      direction: PopoverDirection.bottom,
      width: 310,
      height: 425,
      style: PopoverStyle(
        backgroundColor: const Color(0xF8151722),
        radius: 14,
        arrowHeight: 6,
        arrowWidth: 12,
        barrierColor: Colors.black.withValues(alpha: 0.15),
        shadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.7),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      bodyBuilder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setPopState) {
            return Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: AppColors.primaryMuted,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Icon(Icons.tune_rounded, color: AppColors.primary, size: 15),
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            'Cài đặt trình phát',
                            style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 16),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const Divider(color: Colors.white12, height: 12),

                  Flexible(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 1. Nguồn phát (nếu có nhiều server)
                          if (widget.movie.episodes.length > 1) ...[
                            InkWell(
                              onTap: () {
                                Navigator.pop(ctx);
                                _showServerSelectionPopover(anchorContext);
                              },
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.05),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.white12, width: 0.8),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.dns_rounded, color: AppColors.primary, size: 15),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'Nguồn phát & Máy chủ',
                                            style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                                          ),
                                          Text(
                                            '${widget.movie.episodes[_selectedServerIndex].serverName} • ${_getServerLatencyText(_serverLatencies[_selectedServerIndex], _pingingServers.contains(_selectedServerIndex))}',
                                            style: TextStyle(color: _getServerLatencyColor(_serverLatencies[_selectedServerIndex]), fontSize: 10.5),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Icon(Icons.chevron_right_rounded, color: Colors.white54, size: 18),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],

                          if (_isWebMode) ...[
                            // 2. Độ phân giải (Quality)
                            const Text('Chất lượng video', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 5),
                            Row(
                              children: ['1080p FHD', '720p HD', '480p SD', 'Tự động'].map((q) {
                                final isSel = _selectedQuality == q;
                                final shortLabel = q == 'Tự động' ? 'Auto' : q.split(' ').first;
                                return Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 2),
                                    child: InkWell(
                                      onTap: () {
                                        setState(() => _selectedQuality = q);
                                        setPopState(() {});
                                        if (_isWebMode) {
                                          int targetHeight = -1;
                                          if (q.startsWith('1080')) targetHeight = 1080;
                                          if (q.startsWith('720')) targetHeight = 720;
                                          if (q.startsWith('480')) targetHeight = 480;
                                          webSetQuality(_webPlayerId, targetHeight);
                                        }
                                        _showHudToast('Chất lượng: $q');
                                      },
                                      borderRadius: BorderRadius.circular(6),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(vertical: 5),
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: isSel ? AppColors.primary : Colors.white.withValues(alpha: 0.08),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          shortLabel,
                                          style: TextStyle(
                                            color: isSel ? Colors.white : Colors.white70,
                                            fontSize: 10.5,
                                            fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                            const SizedBox(height: 10),
                          ],
                          // Tỉ lệ hiển thị (Aspect Ratio)
                          const Text('Tỷ lệ hiển thị', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 5),
                          Row(
                            children: [
                              (mode: AspectRatioMode.fit169, label: '16:9 Gốc'),
                              (mode: AspectRatioMode.fillScreen, label: 'Tràn viền'),
                              (mode: AspectRatioMode.zoomCinematic, label: 'Zoom'),
                            ].map((item) {
                              final isSel = _aspectRatioMode == item.mode;
                              return Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 2),
                                  child: InkWell(
                                    onTap: () {
                                      setState(() => _aspectRatioMode = item.mode);
                                      setPopState(() {});
                                      if (_isWebMode) {
                                        final fitStr = item.mode == AspectRatioMode.fillScreen
                                            ? 'fill'
                                            : (item.mode == AspectRatioMode.zoomCinematic ? 'cover' : 'contain');
                                        webSetVideoFit(_webPlayerId, fitStr);
                                      }
                                      _showHudToast('Tỷ lệ: ${item.label}');
                                    },
                                    borderRadius: BorderRadius.circular(6),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(vertical: 5),
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: isSel ? AppColors.primary : Colors.white.withValues(alpha: 0.08),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        item.label,
                                        style: TextStyle(
                                          color: isSel ? Colors.white : Colors.white70,
                                          fontSize: 10.5,
                                          fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 10),

                          // 3. Tốc độ phát (Playback Speed)
                          Text('Tốc độ phát: ${_currentSpeed}x', style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 5),
                          Row(
                            children: [0.75, 1.0, 1.25, 1.5, 2.0].map((s) {
                              final isSel = _currentSpeed == s;
                              return Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 2),
                                  child: InkWell(
                                    onTap: () {
                                      setState(() => _currentSpeed = s);
                                      setPopState(() {});
                                      _setPlaybackSpeed(s);
                                      _showHudToast('Tốc độ: ${s}x');
                                    },
                                    borderRadius: BorderRadius.circular(6),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(vertical: 5),
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: isSel ? AppColors.primary : Colors.white.withValues(alpha: 0.08),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        '${s}x',
                                        style: TextStyle(
                                          color: isSel ? Colors.white : Colors.white70,
                                          fontSize: 10.5,
                                          fontWeight: isSel ? FontWeight.bold : FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 10),

                          // 5. Âm lượng (Volume Slider)
                          Row(
                            children: [
                              IconButton(
                                iconSize: 18,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                                icon: Icon(
                                  _isMuted || _volume == 0
                                      ? Icons.volume_off_rounded
                                      : (_volume < 0.5 ? Icons.volume_down_rounded : Icons.volume_up_rounded),
                                  color: AppColors.primary,
                                ),
                                onPressed: () {
                                  _toggleMute();
                                  setPopState(() {});
                                },
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: SliderTheme(
                                  data: SliderTheme.of(context).copyWith(
                                    trackHeight: 2.5,
                                    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
                                    overlayShape: const RoundSliderOverlayShape(overlayRadius: 8),
                                    activeTrackColor: AppColors.primary,
                                    inactiveTrackColor: Colors.white24,
                                    thumbColor: AppColors.primary,
                                  ),
                                  child: Slider(
                                    value: _isMuted ? 0.0 : _volume,
                                    min: 0.0,
                                    max: 1.0,
                                    onChanged: (val) {
                                      _setVolume(val);
                                      setPopState(() {});
                                    },
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                _isMuted ? 'Mute' : '${(_volume * 100).round()}%',
                                style: const TextStyle(color: Colors.white70, fontSize: 10.5, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                          const Divider(color: Colors.white12, height: 12),

                          // 5. Switches (Auto next & Skip intro)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Tự động chuyển tập', style: TextStyle(color: Colors.white, fontSize: 11.5)),
                              Transform.scale(
                                scale: 0.75,
                                child: Switch(
                                  value: _autoPlayNext,
                                  activeColor: AppColors.primary,
                                  onChanged: (val) {
                                    setState(() => _autoPlayNext = val);
                                    setPopState(() {});
                                  },
                                ),
                              ),
                            ],
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Bỏ qua mở đầu (Skip Intro)', style: TextStyle(color: Colors.white, fontSize: 11.5)),
                              Transform.scale(
                                scale: 0.75,
                                child: Switch(
                                  value: _enableSkipIntro,
                                  activeColor: AppColors.primary,
                                  onChanged: (val) {
                                    setState(() => _enableSkipIntro = val);
                                    setPopState(() {});
                                  },
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
