// ignore_for_file: invalid_use_of_protected_member
part of '../movie_detail_screen.dart';

extension _DetailEpisodes on _MovieDetailScreenState {
  /// Chế độ Lưới số tập (Grid Badges) - Chuyên nghiệp cho anime & phim bộ dài
  Widget _buildNumberGridEpisodes({
    required List<EpisodeItem> displayedEpisodes,
    required int startIndex,
    required MovieDetail movie,
    required List<EpisodeItem> episodes,
    required WatchProgress? progress,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth >= 540 ? 6 : 5;
        return GridView.builder(
          padding: const EdgeInsets.only(top: 4, bottom: 8),
          physics: const BouncingScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 1.55,
          ),
          itemCount: displayedEpisodes.length,
          itemBuilder: (context, idx) {
            final ep = displayedEpisodes[idx];
            final globalIdx = startIndex + idx;
            final isPlayingThis = progress != null && progress.episodeSlug == ep.slug;
            final cleanName = ep.name.trim();
            final epText = cleanName.toLowerCase().startsWith('tập') ? cleanName : 'Tập $cleanName';
            final isFocused = _focusedEpisodeIndex == globalIdx;

            return MouseRegion(
              onEnter: (_) {
                if (_focusedEpisodeIndex != globalIdx) {
                  setState(() => _focusedEpisodeIndex = globalIdx);
                }
              },
              child: TVFocusable(
                showBorder: false,
                scale: 1.04,
                onFocusChange: (focused) {
                  if (focused && _focusedEpisodeIndex != globalIdx) {
                    setState(() => _focusedEpisodeIndex = globalIdx);
                  }
                },
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => PlayerScreen(
                        movie: movie,
                        episode: ep,
                        allEpisodes: episodes,
                        initialPositionSeconds: isPlayingThis ? progress.positionSeconds : 0,
                      ),
                    ),
                  ).then((_) {
                    if (mounted) setState(() {});
                  });
                },
                borderRadius: BorderRadius.circular(8),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  decoration: BoxDecoration(
                    color: isPlayingThis
                        ? AppColors.primary
                        : (isFocused ? Colors.white.withValues(alpha: 0.16) : Colors.white.withValues(alpha: 0.07)),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isPlayingThis
                          ? AppColors.primary
                          : (isFocused ? Colors.white : Colors.white.withValues(alpha: 0.10)),
                      width: isFocused || isPlayingThis ? 1.5 : 0.8,
                    ),
                    boxShadow: (isFocused || isPlayingThis)
                        ? [
                            BoxShadow(
                              color: isPlayingThis
                                  ? AppColors.primary.withValues(alpha: 0.4)
                                  : Colors.white.withValues(alpha: 0.15),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : [],
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isPlayingThis) ...[
                            const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 14),
                            const SizedBox(width: 2),
                          ],
                          Flexible(
                            child: Text(
                              epText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: isPlayingThis || isFocused ? FontWeight.bold : FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (isPlayingThis && progress.durationSeconds > 0)
                        Positioned(
                          bottom: 0,
                          left: 4,
                          right: 4,
                          child: ClipRRect(
                            borderRadius: const BorderRadius.vertical(bottom: Radius.circular(8)),
                            child: LinearProgressIndicator(
                              value: (progress.positionSeconds / progress.durationSeconds).clamp(0.0, 1.0),
                              backgroundColor: Colors.white24,
                              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                              minHeight: 2.5,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// Chế độ Thẻ chi tiết 2 cột (Compact Cards)
  Widget _buildCardEpisodes({
    required List<EpisodeItem> displayedEpisodes,
    required int startIndex,
    required MovieDetail movie,
    required List<EpisodeItem> episodes,
    required WatchProgress? progress,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isMultiCol = constraints.maxWidth >= 460 && displayedEpisodes.length > 4;
        final crossAxisCount = isMultiCol ? 2 : 1;
        final rowCount = (displayedEpisodes.length / crossAxisCount).ceil();

        return ListView.separated(
          padding: const EdgeInsets.only(top: 4, bottom: 8),
          physics: const BouncingScrollPhysics(),
          itemCount: rowCount,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, rowIndex) {
            if (crossAxisCount == 1) {
              final ep = displayedEpisodes[rowIndex];
              return _buildCompactEpisodeCard(
                ep: ep,
                globalIndex: startIndex + rowIndex,
                movie: movie,
                episodes: episodes,
                progress: progress,
                isWide: false,
              );
            }
            final idx1 = rowIndex * 2;
            final idx2 = idx1 + 1;
            return Row(
              children: [
                Expanded(
                  child: _buildCompactEpisodeCard(
                    ep: displayedEpisodes[idx1],
                    globalIndex: startIndex + idx1,
                    movie: movie,
                    episodes: episodes,
                    progress: progress,
                    isWide: true,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: idx2 < displayedEpisodes.length
                      ? _buildCompactEpisodeCard(
                          ep: displayedEpisodes[idx2],
                          globalIndex: startIndex + idx2,
                          movie: movie,
                          episodes: episodes,
                          progress: progress,
                          isWide: true,
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// Thẻ tập thu gọn chuẩn Netflix: 16:9 thumbnail + Tên tập + Thời lượng
  Widget _buildCompactEpisodeCard({
    required EpisodeItem ep,
    required int globalIndex,
    required MovieDetail movie,
    required List<EpisodeItem> episodes,
    required WatchProgress? progress,
    required bool isWide,
  }) {
    final isPlayingThis = progress != null && progress.episodeSlug == ep.slug;
    final cleanName = ep.name.trim();
    final epNum = cleanName.replaceAll(RegExp(r'[^0-9]'), '');
    final epTitle = cleanName.toLowerCase().startsWith('tập') ? cleanName : 'Tập $cleanName';
    final duration = movie.time.isNotEmpty ? movie.time : '45 phút';
    final isFocused = _focusedEpisodeIndex == globalIndex;

    return MouseRegion(
      onEnter: (_) {
        if (_focusedEpisodeIndex != globalIndex) {
          setState(() => _focusedEpisodeIndex = globalIndex);
        }
      },
      child: TVFocusable(
        showBorder: false,
        scale: 1.02,
        onFocusChange: (focused) {
          if (focused && _focusedEpisodeIndex != globalIndex) {
            setState(() => _focusedEpisodeIndex = globalIndex);
          }
        },
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => PlayerScreen(
                movie: movie,
                episode: ep,
                allEpisodes: episodes,
                initialPositionSeconds: isPlayingThis ? progress.positionSeconds : 0,
              ),
            ),
          );
        },
        borderRadius: BorderRadius.circular(8),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: isWide ? 66 : 74,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: isPlayingThis
                ? AppColors.primary.withValues(alpha: 0.18)
                : (isFocused
                    ? Colors.white.withValues(alpha: 0.14)
                    : const Color(0xFF1E2028).withValues(alpha: 0.5)),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isPlayingThis
                  ? AppColors.primary
                  : (isFocused ? Colors.white : Colors.white.withValues(alpha: 0.08)),
              width: isFocused || isPlayingThis ? 1.5 : 1.0,
            ),
            boxShadow: isPlayingThis
                ? [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.35),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : (isFocused
                    ? [
                        BoxShadow(
                          color: Colors.white.withValues(alpha: 0.25),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : []),
          ),
          child: Row(
            children: [
              // 1. Thumbnail 16:9 với badge "Tập X"
              AspectRatio(
                aspectRatio: 16 / 9,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CachedPosterImage(
                        imageUrl: movie.backdropUrl,
                        fit: BoxFit.cover,
                        alignment: Alignment.center,
                      ),
                      Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Color(0xB3000000)],
                            stops: [0.3, 1.0],
                          ),
                        ),
                      ),
                      if (isFocused)
                        const Center(
                          child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 24),
                        ),
                      Positioned(
                        left: 5,
                        bottom: 3,
                        child: Text(
                          epNum.isNotEmpty ? 'Tập $epNum' : cleanName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                            shadows: [Shadow(color: Colors.black, blurRadius: 4)],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(width: 10),

              // 2. Tiêu đề tập & Thông tin gọn gàng (Không có miêu tả lặp lại vô nghĩa)
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      epTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: isWide ? 13.5 : 15,
                        fontWeight: FontWeight.bold,
                        color: isFocused ? Colors.white : const Color(0xFFEEEEEE),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Text(
                          duration,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF9E9E9E),
                          ),
                        ),
                        if (isPlayingThis) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                            decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(3),
                            ),
                            child: const Text(
                              'ĐANG XEM',
                              style: TextStyle(color: Colors.white, fontSize: 8.5, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Trạng thái 2 — Chế độ Danh sách tập (Episodes View: 35% Trái / 65% Phải)
  Widget _buildEpisodesView(
    MovieDetail movie,
    List<EpisodeItem> episodes,
    WatchProgress? progress,
  ) {
    const chunkSize = 40;
    final totalChunks = (episodes.length / chunkSize).ceil();
    final currentChunk = _selectedChunkIndex.clamp(0, totalChunks > 0 ? totalChunks - 1 : 0);
    final startIndex = currentChunk * chunkSize;
    final endIndex = (startIndex + chunkSize).clamp(0, episodes.length);
    final displayedEpisodes = episodes.isNotEmpty ? episodes.sublist(startIndex, endIndex) : <EpisodeItem>[];

    return Padding(
      padding: const EdgeInsets.fromLTRB(36, 10, 36, 24),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Cột trái (35%): Thông tin phim, Server, Khoảng tập
          Expanded(
            flex: 35,
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    movie.name,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Đang chiếu: ${movie.episodeCurrent} • ${movie.time}',
                    style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                  ),
                  if (movie.episodes.length > 1) ...[
                    const SizedBox(height: 22),
                    const Text(
                      'Máy chủ phát:',
                      style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 10),
                    ...List.generate(movie.episodes.length, (idx) {
                      return _buildServerSelectTile(
                        movie.episodes[idx].serverName,
                        idx == _selectedServerIndex,
                        () {
                          setState(() {
                            _selectedServerIndex = idx;
                            _selectedChunkIndex = 0;
                          });
                        },
                      );
                    }),
                  ],
                  if (totalChunks > 1) ...[
                    const SizedBox(height: 20),
                    const Text(
                      'Khoảng tập:',
                      style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 10),
                    ...List.generate(totalChunks, (c) {
                      final s = c * chunkSize + 1;
                      final e = ((c + 1) * chunkSize).clamp(0, episodes.length);
                      return _buildServerSelectTile(
                        'Tập $s - $e',
                        c == currentChunk,
                        () => setState(() => _selectedChunkIndex = c),
                      );
                    }),
                  ],
                ],
              ),
            ),
          ),

          const SizedBox(width: 32),

          // Cột phải (65%): Lưới các nút tập 4 cột rộng rãi (#1E2028, bo góc 10px)
          Expanded(
            flex: 65,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Danh sách tập (${displayedEpisodes.length}/${episodes.length} tập)',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: displayedEpisodes.isEmpty
                      ? const Center(
                          child: Text('Không có tập phim nào.', style: TextStyle(color: AppColors.textSecondary)),
                        )
                      : GridView.builder(
                          physics: const BouncingScrollPhysics(),
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 4,
                            mainAxisExtent: 44,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 10,
                          ),
                          itemCount: displayedEpisodes.length,
                          itemBuilder: (context, idx) {
                            final ep = displayedEpisodes[idx];
                            final isPlayingThis = progress?.episodeSlug == ep.slug;

                            return TVFocusable(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => PlayerScreen(
                                      movie: movie,
                                      episode: ep,
                                      allEpisodes: episodes,
                                      initialPositionSeconds: isPlayingThis ? (progress?.positionSeconds ?? 0) : 0,
                                    ),
                                  ),
                                );
                              },
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                height: 44,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: isPlayingThis
                                      ? AppColors.primary
                                      : AppColors.surfaceLight,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: isPlayingThis
                                        ? AppColors.primary
                                        : AppColors.borderLight,
                                    width: 1,
                                  ),
                                ),
                                child: Text(
                                  ep.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: isPlayingThis ? AppColors.textPrimary : AppColors.textSecondary,
                                    fontSize: 13,
                                    fontWeight: isPlayingThis ? FontWeight.bold : FontWeight.w500,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
