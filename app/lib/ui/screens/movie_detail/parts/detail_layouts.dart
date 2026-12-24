// ignore_for_file: invalid_use_of_protected_member
part of '../movie_detail_screen.dart';

extension _DetailLayouts on _MovieDetailScreenState {
  /// Thanh điều hướng trên cùng: chỉ giữ lại nút tròn ← ở góc trên bên trái
  Widget _buildTopNavBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(36, 10, 32, 4),
      child: Row(
        children: [
          // Bên trái: Nút tròn ← (thoát trang hoặc quay lại tổng quan)
          TVFocusable(
            onPressed: () {
              if (_viewMode != DetailViewMode.overview) {
                setState(() => _viewMode = DetailViewMode.overview);
              } else {
                Navigator.pop(context);
              }
            },
            borderRadius: BorderRadius.circular(22),
            child: Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.55),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white24, width: 0.8),
              ),
              child: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 22),
            ),
          ),

          // Ở Trạng thái 2 & 3: Thêm khoảng cách 12px và chữ "Quay lại tổng quan"
          if (_viewMode != DetailViewMode.overview) ...[
            const SizedBox(width: 12),
            GestureDetector(
              onTap: () => setState(() => _viewMode = DetailViewMode.overview),
              child: const Text(
                'Quay lại tổng quan',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCurrentStateView(
    MovieDetail movie,
    MovieItem movieItem,
    List<EpisodeItem> episodes,
    WatchProgress? progress,
  ) {
    switch (_viewMode) {
      case DetailViewMode.overview:
        return _buildOverviewView(movie, movieItem, episodes, progress);
      case DetailViewMode.episodes:
        return _buildEpisodesView(movie, episodes, progress);
      case DetailViewMode.similar:
        return _buildSimilarView(movie);
    }
  }

  /// Trạng thái 1 — Màn hình Chi tiết tổng quan (Hero Backdrop tràn viền)
  /// Trạng thái 1 — Màn hình Chi tiết tổng quan chuẩn Netflix TV
  Widget _buildOverviewView(
    MovieDetail movie,
    MovieItem movieItem,
    List<EpisodeItem> episodes,
    WatchProgress? progress,
  ) {
    final resumeEp = progress != null && progress.episodeSlug.isNotEmpty
        ? episodes.firstWhere((e) => e.slug == progress.episodeSlug, orElse: () => episodes.first)
        : (episodes.isNotEmpty ? episodes.first : null);

    // Logic phim lẻ vs phim bộ:
    // Phim lẻ: khi movie.type == 'single' hoặc tất cả các server đều chỉ có <= 1 tập (ví dụ Tập Full).
    // Phim bộ: chỉ khi có ít nhất 1 server có từ 2 tập trở lên.
    final maxEpisodesAcrossServers = movie.episodes.fold<int>(
      0,
      (max, s) => s.serverData.length > max ? s.serverData.length : max,
    );
    final isSingleEpisodeMovie = movie.type == 'single' || maxEpisodesAcrossServers <= 1;

    // Cắt bỏ phần tên phụ sau dấu / ở tiêu đề chính
    final mainTitle = movie.name.split('/').first.trim();

    // Nhãn nút phát chuẩn xác: luôn hiển thị đúng tập đang xem dở
    final playLabel = episodes.isEmpty
        ? 'Chưa có nguồn phát'
        : (progress != null && resumeEp != null
            ? (progress.positionSeconds > 10
                ? 'Tiếp tục ${resumeEp.name}'
                : 'Xem ${resumeEp.name}')
            : 'Xem ${episodes.first.name}');

    final overviewLeft = SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // 1. Clear Logo Art hoặc Tiêu đề phim
            if (movie.clearLogoUrl != null && movie.clearLogoUrl!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 76, maxWidth: 340),
                  child: CachedPosterImage(
                    imageUrl: movie.clearLogoUrl!,
                    fit: BoxFit.contain,
                  ),
                ),
              )
            else ...[
              Text(
                mainTitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -0.5,
                  height: 1.15,
                ),
              ),
              if (movie.originName.isNotEmpty && movie.originName != mainTitle) ...[
                const SizedBox(height: 4),
                Text(
                  movie.originName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.bodyMedium.copyWith(color: AppColors.textMuted),
                ),
              ],
              const SizedBox(height: 10),
            ],

            // 2. Metadata badges (Năm, Chất lượng, Ngôn ngữ, Thời lượng, Điểm, Nhà mạng/Hãng phim)
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (movie.year > 0)
                  Text(
                    '${movie.year}',
                    style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    border: Border.all(color: Colors.white30, width: 0.8),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    movie.quality.isNotEmpty ? movie.quality : 'FHD',
                    style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.bold),
                  ),
                ),
                if (movie.lang.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.18),
                      border: Border.all(color: AppColors.primary.withValues(alpha: 0.4), width: 0.8),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      movie.lang,
                      style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w600),
                    ),
                  ),
                if (movie.time.isNotEmpty)
                  Text(
                    movie.time,
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                if (movie.voteAverage > 0)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.star_rounded, color: AppColors.star, size: 15),
                      const SizedBox(width: 3),
                      Text(
                        movie.voteAverage.toStringAsFixed(1),
                        style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                if (movie.networks.isNotEmpty)
                  ...movie.networks.take(2).map((n) => Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: Colors.white24, width: 0.5),
                        ),
                        child: Text(
                          n.name,
                          style: const TextStyle(color: Colors.white70, fontSize: 10.5, fontWeight: FontWeight.w600),
                        ),
                      ))
                else if (movie.productionCompanies.isNotEmpty)
                  ...movie.productionCompanies.take(1).map((c) => Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: Colors.white24, width: 0.5),
                        ),
                        child: Text(
                          c.name,
                          style: const TextStyle(color: Colors.white70, fontSize: 10.5, fontWeight: FontWeight.w600),
                        ),
                      )),
              ],
            ),
            const SizedBox(height: 12),

            // 3. Tóm tắt 3 dòng
            Text(
              movie.content.isNotEmpty
                  ? _cleanContent(movie.content)
                  : 'Chưa có tóm tắt cho phim này.',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.bodyMedium.copyWith(color: AppColors.textSecondary, height: 1.45),
            ),
            const SizedBox(height: 10),

            // 4. Diễn viên & Đạo diễn
            if (movie.actors.isNotEmpty && movie.actors.first.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: RichText(
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  text: TextSpan(
                    style: const TextStyle(fontSize: 12.5),
                    children: [
                      const TextSpan(text: 'Diễn viên: ', style: TextStyle(color: AppColors.textMuted)),
                      TextSpan(
                        text: movie.actors.take(5).join(', '),
                        style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
              ),
            if (movie.directors.isNotEmpty && movie.directors.first.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: RichText(
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  text: TextSpan(
                    style: const TextStyle(fontSize: 12.5),
                    children: [
                      const TextSpan(text: 'Đạo diễn: ', style: TextStyle(color: AppColors.textMuted)),
                      TextSpan(
                        text: movie.directors.join(', '),
                        style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 12),

            // Chọn Server phát cho phim lẻ nếu có nhiều bản
            if (isSingleEpisodeMovie && movie.episodes.length > 1) ...[
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: List.generate(movie.episodes.length, (sIdx) {
                  final isServerSelected = _selectedServerIndex == sIdx;
                  return TVFocusable(
                    showBorder: false,
                    onPressed: () {
                      setState(() {
                        _selectedServerIndex = sIdx;
                      });
                    },
                    borderRadius: BorderRadius.circular(6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: isServerSelected ? AppColors.primary : Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: isServerSelected ? AppColors.primary : Colors.white24,
                          width: 1,
                        ),
                      ),
                      child: Text(
                        movie.episodes[sIdx].serverName,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: isServerSelected ? FontWeight.bold : FontWeight.w500,
                        ),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 12),
            ],

            // 5. Nút CTA chính (Đỏ Movix)
            SizedBox(
              width: double.infinity,
              height: 44,
              child: _buildPrimaryPlayButton(
                label: playLabel,
                available: episodes.isNotEmpty,
                onTap: () {
                  if (episodes.isNotEmpty && resumeEp != null) {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => PlayerScreen(
                          movie: movie,
                          episode: resumeEp,
                          allEpisodes: episodes,
                          initialPositionSeconds: progress?.positionSeconds ?? 0,
                        ),
                      ),
                    ).then((_) {
                      if (mounted) setState(() {});
                    });
                  } else {
                    AppToast.show(context, 'Phim hiện chưa có nguồn phát trực tuyến', icon: Icons.info_outline_rounded);
                  }
                },
              ),
            ),
            const SizedBox(height: 10),

            // 6. Hàng nút hành động phụ: Nút tròn Lưu/Thích/Chia sẻ + Tương tự/Bình luận
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ValueListenableBuilder<List<MovieItem>>(
                  valueListenable: _userStorage.myListNotifier,
                  builder: (context, _, __) {
                    final inList = _userStorage.isInMyList(movie.slug, tmdbId: movie.tmdbId);
                    return _buildCircleActionButton(
                      icon: inList ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                      tooltip: inList ? 'Đã lưu' : 'Lưu phim',
                      color: inList ? AppColors.primary : Colors.white,
                      onTap: () => _userStorage.toggleMyList(movieItem),
                    );
                  },
                ),
                _buildCircleActionButton(
                  icon: _isLiked ? Icons.thumb_up_rounded : Icons.thumb_up_outlined,
                  tooltip: 'Thích',
                  color: _isLiked ? AppColors.primary : Colors.white,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _isLiked = !_isLiked);
                  },
                ),
                _buildCircleActionButton(
                  icon: Icons.share_outlined,
                  tooltip: 'Chia sẻ',
                  onTap: () => _shareMovie(movie),
                ),
                if (!isSingleEpisodeMovie)
                  _buildSecondaryActionButton(
                    icon: Icons.grid_view_rounded,
                    label: 'Tương tự',
                    onTap: () => setState(() => _viewMode = DetailViewMode.similar),
                  ),
                _buildSecondaryActionButton(
                  icon: Icons.chat_bubble_outline_rounded,
                  label: 'Bình luận',
                  onTap: () => _showCommentsModal(context, movie),
                ),
              ],
            ),

            // 7. Diễn viên & Vai diễn
            if (movie.tmdbCast.isNotEmpty || movie.actors.isNotEmpty) ...[
              const SizedBox(height: 18),
              CastListWidget(
                tmdbCast: movie.tmdbCast,
                fallbackActors: movie.actors,
              ),
            ],

            // 8. Trọn bộ sưu tập (cho phim bộ nếu có)
            if (!isSingleEpisodeMovie && movie.collectionId != null)
              CollectionWidget(
                collectionId: movie.collectionId!,
                collectionName: movie.collectionName ?? '',
                currentMovieSlug: movie.slug,
                currentTmdbId: movie.tmdbId,
              ),
          ],
        ),
      ),
    );

    // Nếu phim chỉ có 1 tập (phim lẻ): bố cục 2 cột (Thông tin trái 48%, Đề xuất/Bộ sưu tập phải 52%)
    if (isSingleEpisodeMovie) {
      return Padding(
        padding: const EdgeInsets.only(left: 36, right: 28, bottom: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              flex: 48,
              child: Center(child: overviewLeft),
            ),
            const SizedBox(width: 24),
            Expanded(
              flex: 52,
              child: _buildSingleMovieRightPanel(movie),
            ),
          ],
        ),
      );
    }

    // Nếu phim có nhiều tập: bố cục 2 cột (Thông tin trái 46%, Danh sách tập phải 54%)
    return Padding(
      padding: const EdgeInsets.only(left: 36, right: 28, bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            flex: 46,
            child: Center(child: overviewLeft),
          ),
          const SizedBox(width: 24),
          Expanded(
            flex: 54,
            child: _buildNetflixEpisodeList(movie, episodes, progress),
          ),
        ],
      ),
    );
  }

  /// Cột bên phải dành riêng cho Phim lẻ:
  /// 1. Trọn bộ sưu tập (nếu có)
  /// 2. Lưới 3 cột Phim tương tự & Đề xuất (TMDb Smart Match)
  Widget _buildSingleMovieRightPanel(MovieDetail movie) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.30),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08), width: 1),
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (movie.collectionId != null) ...[
            CollectionWidget(
              collectionId: movie.collectionId!,
              collectionName: movie.collectionName ?? '',
              currentMovieSlug: movie.slug,
              currentTmdbId: movie.tmdbId,
            ),
            const SizedBox(height: 16),
          ],
          Row(
            children: [
              const Icon(Icons.auto_awesome_rounded, color: AppColors.primaryLight, size: 16),
              const SizedBox(width: 6),
              Text('Phim tương tự & Đề xuất', style: AppTypography.titleMedium),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.primaryMuted,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: AppColors.primaryBorder, width: 0.8),
                ),
                child: Text(
                  'TMDb Smart Match',
                  style: AppTypography.badge.copyWith(color: AppColors.primaryLight, fontSize: 10),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Consumer(
              builder: (context, ref, _) {
                final similarAsync = ref.watch(similarMoviesProvider(movie));
                return similarAsync.when(
                  data: (movies) {
                    final filtered = movies.where((m) => m.slug != movie.slug).toList();
                    if (filtered.isEmpty) {
                      return Center(
                        child: Text(
                          'Đang cập nhật đề xuất phù hợp...',
                          style: AppTypography.bodySmall.copyWith(color: AppColors.textMuted),
                        ),
                      );
                    }
                    return GridView.builder(
                      physics: const BouncingScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: 0.60,
                      ),
                      itemCount: filtered.length,
                      itemBuilder: (context, idx) {
                        final item = filtered[idx];
                        return TVFocusable(
                          onPressed: () {
                            Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(
                                builder: (context) => MovieDetailScreen(
                                  slug: item.slug,
                                  tmdbId: item.tmdbId,
                                  tmdbMediaType: item.tmdbMediaType,
                                  previewMovie: item,
                                ),
                              ),
                            );
                          },
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.white.withValues(alpha: 0.08), width: 0.8),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(9),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  CachedPosterImage(
                                    imageUrl: item.fullPosterUrl,
                                    fit: BoxFit.cover,
                                    memCacheWidth: 260,
                                    memCacheHeight: 390,
                                  ),
                                  Positioned.fill(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            Colors.transparent,
                                            Colors.black.withValues(alpha: 0.85),
                                          ],
                                          stops: const [0.55, 1.0],
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (item.quality.isNotEmpty)
                                    Positioned(
                                      top: 6,
                                      right: 6,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: Colors.black.withValues(alpha: 0.72),
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          item.quality,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ),
                                  Positioned(
                                    left: 8,
                                    right: 8,
                                    bottom: 8,
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          item.name,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTypography.bodySmall.copyWith(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w600,
                                            height: 1.2,
                                          ),
                                        ),
                                        if (item.year > 0)
                                          Text(
                                            '${item.year}',
                                            style: AppTypography.labelSmall.copyWith(
                                              color: AppColors.textMuted,
                                              fontSize: 10.5,
                                            ),
                                          ),
                                      ],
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
                  loading: () => const PosterGridSkeleton(
                    itemCount: 6,
                    crossAxisCount: 3,
                    childAspectRatio: 0.60,
                  ),
                  error: (_, __) => const SizedBox.shrink(),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// Danh sách tập bên phải chuẩn Apple TV / Netflix:
  /// - Được đặt trong Side Panel tối mờ (Frosted Dark Glass) đồng bộ tự nhiên với nền
  /// - Hỗ trợ chuyển đổi linh hoạt: Lưới số tập (Grid Badges) và Thẻ chi tiết (Cards)
  /// - Phân đoạn thông minh: Tự động chia nhóm 50 tập/tab (hoặc 25) giúp thao tác nhanh
  Widget _buildNetflixEpisodeList(
    MovieDetail movie,
    List<EpisodeItem> episodes,
    WatchProgress? progress,
  ) {
    if (episodes.isEmpty) return const SizedBox.shrink();

    final isGrid = _userSetEpisodeGridMode ?? (episodes.length > 30);

    final chunkSize = isGrid
        ? (episodes.length > 100 ? 50 : 25)
        : 20;

    final totalChunks = (episodes.length / chunkSize).ceil();
    final currentChunk = _selectedChunkIndex.clamp(0, totalChunks > 0 ? totalChunks - 1 : 0);
    final startIndex = currentChunk * chunkSize;
    final endIndex = (startIndex + chunkSize).clamp(0, episodes.length);
    final displayedEpisodes = episodes.isNotEmpty ? episodes.sublist(startIndex, endIndex) : <EpisodeItem>[];

    return Container(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.30),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 1,
        ),
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Tiêu đề + Server + Nút chuyển chế độ xem (Lưới số vs Thẻ)
          Row(
            children: [
              const Text(
                'Danh sách tập',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${episodes.length} tập',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.white.withValues(alpha: 0.8),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Spacer(),

              // Chọn Server phát (nếu có từ 2 server trở lên)
              if (movie.episodes.length > 1) ...[
                ...List.generate(movie.episodes.length, (sIdx) {
                  final isServerSelected = _selectedServerIndex == sIdx;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: TVFocusable(
                      showBorder: false,
                      onPressed: () {
                        setState(() {
                          _selectedServerIndex = sIdx;
                          _selectedChunkIndex = 0;
                        });
                      },
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: isServerSelected ? AppColors.primary : Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: isServerSelected ? AppColors.primary : Colors.white.withValues(alpha: 0.12),
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          movie.episodes[sIdx].serverName,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: isServerSelected ? FontWeight.bold : FontWeight.normal,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ],

              // Nút Toggle chuyển đổi giữa Lưới số tập và Thẻ chi tiết
              Tooltip(
                message: isGrid ? 'Chuyển sang dạng Thẻ chi tiết' : 'Chuyển sang dạng Lưới số tập',
                child: TVFocusable(
                  showBorder: false,
                  onPressed: () {
                    setState(() {
                      _userSetEpisodeGridMode = !isGrid;
                      _selectedChunkIndex = 0;
                    });
                  },
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.14), width: 0.8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isGrid ? Icons.view_agenda_rounded : Icons.grid_view_rounded,
                          color: Colors.white70,
                          size: 14,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          isGrid ? 'Thẻ' : 'Số',
                          style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),

          // Thanh phân đoạn khoảng tập (Tập 1 - 50, Tập 51 - 100...)
          if (totalChunks > 1) ...[
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: List.generate(totalChunks, (c) {
                  final isChunkSelected = c == currentChunk;
                  final cStart = c * chunkSize + 1;
                  final cEnd = ((c + 1) * chunkSize).clamp(1, episodes.length);
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: TVFocusable(
                      showBorder: false,
                      onPressed: () => setState(() => _selectedChunkIndex = c),
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                        decoration: BoxDecoration(
                          color: isChunkSelected ? AppColors.primary : Colors.white.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: isChunkSelected ? AppColors.primary : Colors.white.withValues(alpha: 0.10),
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          'Tập $cStart - $cEnd',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: isChunkSelected ? FontWeight.bold : FontWeight.w500,
                            color: isChunkSelected ? Colors.white : Colors.white70,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ],
          const SizedBox(height: 10),

          // Body: Lưới số tập (Chế độ A) hoặc Thẻ chi tiết (Chế độ B)
          Expanded(
            child: isGrid
                ? _buildNumberGridEpisodes(
                    displayedEpisodes: displayedEpisodes,
                    startIndex: startIndex,
                    movie: movie,
                    episodes: episodes,
                    progress: progress,
                  )
                : _buildCardEpisodes(
                    displayedEpisodes: displayedEpisodes,
                    startIndex: startIndex,
                    movie: movie,
                    episodes: episodes,
                    progress: progress,
                  ),
          ),
        ],
      ),
    );
  }
}
