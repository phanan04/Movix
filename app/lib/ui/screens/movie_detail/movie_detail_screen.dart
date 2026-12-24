import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api/phim_api_service.dart';
import '../../../core/cache/user_storage.dart';
import '../../../core/models/movie_model.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../providers/movie_providers.dart';
import '../../widgets/cached_poster_image.dart';
import '../../widgets/episode_grid_widget.dart';
import '../../widgets/movie_card.dart';
import '../../widgets/rating_badge.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/app_state_views.dart';
import '../../widgets/shimmer_loading.dart';
import '../../widgets/tv_focusable.dart';
import '../player/player_screen.dart';
import 'widgets/movie_comments_widget.dart';
import 'widgets/cast_list_widget.dart';
import 'widgets/collection_widget.dart';
import 'widgets/reviews_widget.dart';

part 'parts/detail_layouts.dart';
part 'parts/detail_episodes.dart';
part 'parts/detail_extras.dart';

enum DetailViewMode {
  overview,
  episodes,
  similar,
}

class MovieDetailScreen extends ConsumerStatefulWidget {
  final String slug;
  final int? tmdbId;
  final String? tmdbMediaType;
  final MovieItem? previewMovie;
  final String? heroTag;

  const MovieDetailScreen({
    super.key,
    required this.slug,
    this.tmdbId,
    this.tmdbMediaType,
    this.previewMovie,
    this.heroTag,
  });

  @override
  ConsumerState<MovieDetailScreen> createState() => _MovieDetailScreenState();
}

class _MovieDetailScreenState extends ConsumerState<MovieDetailScreen> {
  final UserStorage _userStorage = UserStorage();
  int _selectedServerIndex = 0;
  int _selectedChunkIndex = 0;
  bool _isDescriptionExpanded = false;
  DetailViewMode _viewMode = DetailViewMode.overview;
  int _focusedEpisodeIndex = 0;
  bool _isLiked = false;
  bool? _userSetEpisodeGridMode;
  int _selectedMobileFeedbackTab = 0;

  MovieDetailRequest get _detailRequest => MovieDetailRequest(
        slug: widget.slug,
        tmdbId: widget.tmdbId,
        tmdbMediaType: widget.tmdbMediaType,
        previewMovie: widget.previewMovie,
      );

  /// Sao chép tên phim kèm trang TMDb (nếu có) để người dùng dán vào nơi cần chia sẻ
  Future<void> _shareMovie(MovieDetail movie) async {
    final hasLink = movie.tmdbId != null;
    final mediaType = movie.tmdbMediaType ?? (movie.type == 'single' ? 'movie' : 'tv');
    final text = hasLink
        ? '${movie.name}\nhttps://www.themoviedb.org/$mediaType/${movie.tmdbId}'
        : movie.name;
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    AppToast.show(
      context,
      hasLink ? 'Đã sao chép liên kết phim' : 'Đã sao chép tên phim',
      icon: Icons.link_rounded,
    );
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(movieDetailProvider(_detailRequest));

    return Scaffold(
      backgroundColor: AppColors.background,
      body: detailAsync.when(
        data: (movie) => _buildContent(movie),
        loading: () => const MovieDetailSkeleton(),
        error: (err, _) => Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
              onPressed: () => Navigator.pop(context),
            ),
          ),
          body: AppErrorStateWidget(
            message: err.toString(),
            onRetry: () => ref.invalidate(movieDetailProvider(_detailRequest)),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(MovieDetail movie) {
    final movieItem = MovieItem(
      id: movie.id,
      name: movie.name,
      originName: movie.originName,
      slug: movie.slug,
      thumbUrl: movie.thumbUrl,
      posterUrl: movie.posterUrl,
      year: movie.year,
      episodeCurrent: movie.episodeCurrent,
      quality: movie.quality,
      lang: movie.lang,
      time: movie.time,
      categoryNames: movie.categories.map((c) => c.name).toList(),
      voteAverage: movie.voteAverage,
      tmdbId: movie.tmdbId,
      tmdbMediaType: movie.tmdbMediaType,
    );

    final episodes = movie.episodes.isNotEmpty
        ? (_selectedServerIndex < movie.episodes.length
            ? movie.episodes[_selectedServerIndex].serverData
            : movie.episodes.first.serverData)
        : <EpisodeItem>[];

    // Check watch progress to resume
    final progress = _userStorage.getProgress(movie.slug);

    // Tự động nhảy sang trang tab khoảng tập tương ứng của tập đang xem dở
    if (_selectedChunkIndex == 0 && progress != null && progress.episodeSlug.isNotEmpty && episodes.isNotEmpty) {
      final epIdx = episodes.indexWhere((e) => e.slug == progress.episodeSlug);
      if (epIdx >= 0) {
        _selectedChunkIndex = epIdx ~/ 20;
      }
    }

    final isTabletLandscape = MediaQuery.of(context).size.width >= 600;
    if (isTabletLandscape) {
      return _buildTabletLandscapeContent(movie, movieItem, episodes, progress);
    }

    return RefreshIndicator(
      color: AppColors.primary,
      backgroundColor: AppColors.surface,
      onRefresh: () async {
        ref.invalidate(movieDetailProvider(_detailRequest));
        return ref.read(movieDetailProvider(_detailRequest).future);
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        slivers: [
        // 1. Collapsing Backdrop Header with Back & Bookmark
        SliverAppBar(
          expandedHeight: 320,
          pinned: true,
          backgroundColor: AppColors.background,
          elevation: 0,
          leading: IconButton(
            icon: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.5),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 18),
            ),
            onPressed: () => Navigator.pop(context),
          ),
          actions: [
            ValueListenableBuilder<List<MovieItem>>(
              valueListenable: _userStorage.myListNotifier,
              builder: (context, _, __) {
                final inList = _userStorage.isInMyList(movie.slug, tmdbId: movie.tmdbId);
                return IconButton(
                  icon: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.5),
                      shape: BoxShape.circle,
                    ),
                    child: PopIconSwitch(
                      child: Icon(
                        inList ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                        key: ValueKey(inList),
                        color: inList ? AppColors.primary : Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                  onPressed: () {
                    _userStorage.toggleMyList(movieItem);
                  },
                );
              },
            ),
            IconButton(
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.5),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.share_outlined, color: Colors.white, size: 20),
              ),
              onPressed: () => _shareMovie(movie),
            ),
            const SizedBox(width: 8),
          ],
          flexibleSpace: FlexibleSpaceBar(
            collapseMode: CollapseMode.parallax,
            background: Stack(
              fit: StackFit.expand,
              children: [
                if (widget.heroTag != null)
                  Hero(
                    tag: widget.heroTag!,
                    child: CachedPosterImage(
                      imageUrl: movie.backdropUrl.isNotEmpty ? movie.backdropUrl : movie.verticalPosterUrl,
                      fit: BoxFit.cover,
                      alignment: const Alignment(0.0, -0.15),
                    ),
                  )
                else
                  CachedPosterImage(
                    imageUrl: movie.backdropUrl.isNotEmpty ? movie.backdropUrl : movie.verticalPosterUrl,
                    fit: BoxFit.cover,
                    alignment: const Alignment(0.0, -0.15),
                  ),
                Container(
                  color: Colors.black.withValues(alpha: 0.18),
                ),
                Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x800F1014),
                        Colors.transparent,
                        Color(0xE60F1014),
                        Color(0xFF0F1014),
                      ],
                      stops: [0.0, 0.35, 0.82, 1.0],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        // 2. Info and Action Details
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Title or Clear Logo (Feature 4)
                if (movie.clearLogoUrl != null && movie.clearLogoUrl!.isNotEmpty) ...[
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 65, maxWidth: 260),
                    child: CachedPosterImage(
                      imageUrl: movie.clearLogoUrl!,
                      fit: BoxFit.contain,
                      alignment: Alignment.centerLeft,
                    ),
                  ),
                  const SizedBox(height: 6),
                ] else ...[
                  Text(
                    movie.name.split('/').first.trim(),
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      letterSpacing: -0.5,
                      shadows: [
                        Shadow(color: Colors.black, blurRadius: 4, offset: Offset(0, 1)),
                      ],
                    ),
                  ),
                ],
                if (movie.originName.isNotEmpty && (movie.clearLogoUrl != null || movie.originName != movie.name)) ...[
                  const SizedBox(height: 4),
                  Text(
                    movie.originName,
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
                const SizedBox(height: 12),

                // Metadata Badges (Rating, Year, Quality, Time, Studios)
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (movie.voteAverage > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1F222A),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: const Color(0xFF35383F), width: 0.8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.star_rounded, color: Color(0xFFFFB800), size: 13),
                            const SizedBox(width: 3),
                            Text(
                              movie.voteAverage.toStringAsFixed(1),
                              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    if (movie.year > 0)
                      Text('${movie.year}', style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.white38, width: 0.8),
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: Text(
                        movie.quality.isNotEmpty ? movie.quality : 'HD',
                        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.white38, width: 0.8),
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: Text(
                        movie.lang.isNotEmpty ? movie.lang : 'Vietsub',
                        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                      ),
                    ),
                    if (movie.time.isNotEmpty)
                      Text(
                        movie.time,
                        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                    // Hãng sản xuất & Mạng lưới phát sóng (Feature 6)
                    if (movie.networks.isNotEmpty || movie.productionCompanies.isNotEmpty) ...[
                      ...[...movie.networks, ...movie.productionCompanies].take(2).map((comp) {
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: Colors.white24, width: 0.6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (comp.logoUrl != null) ...[
                                CachedPosterImage(
                                  imageUrl: comp.logoUrl!,
                                  height: 11,
                                  fit: BoxFit.contain,
                                ),
                                const SizedBox(width: 4),
                              ],
                              Text(
                                comp.name,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ],
                ),
                const SizedBox(height: 14),

                // Categories Tags
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: movie.categories.map((c) {
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border, width: 0.5),
                      ),
                      child: Text(
                        c.name,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 18),

                // Main Play / Resume Button
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      if (episodes.isNotEmpty) {
                        final resumeEp = progress != null
                            ? episodes.firstWhere(
                                (e) => e.slug == progress.episodeSlug,
                                orElse: () => episodes.first,
                              )
                            : episodes.first;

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
                    icon: Icon(
                      episodes.isNotEmpty ? Icons.play_arrow_rounded : Icons.schedule_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                    label: Text(
                      episodes.isEmpty
                          ? 'Chưa có nguồn phát'
                          : (progress != null
                              ? (progress.positionSeconds > 10
                                  ? 'Tiếp tục xem: ${progress.episodeName.isNotEmpty ? progress.episodeName : "Tập ${progress.episodeSlug}"}'
                                  : 'Xem: ${progress.episodeName.isNotEmpty ? progress.episodeName : "Tập ${progress.episodeSlug}"}')
                              : 'Xem ${episodes.first.name}'),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: episodes.isNotEmpty ? AppColors.primary : const Color(0xFF2B2E38),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Mobile Action Bar: Danh sách, Thích, Chia sẻ
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    ValueListenableBuilder<List<MovieItem>>(
                      valueListenable: _userStorage.myListNotifier,
                      builder: (context, _, __) {
                        final inList = _userStorage.isInMyList(movie.slug, tmdbId: movie.tmdbId);
                        return _buildMobileActionItem(
                          icon: inList ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                          label: 'Danh sách',
                          color: inList ? AppColors.primary : AppColors.textPrimary,
                          onTap: () => _userStorage.toggleMyList(movieItem),
                        );
                      },
                    ),
                    _buildMobileActionItem(
                      icon: _isLiked ? Icons.thumb_up_rounded : Icons.thumb_up_outlined,
                      label: 'Thích',
                      color: _isLiked ? AppColors.primary : AppColors.textPrimary,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _isLiked = !_isLiked);
                      },
                    ),
                    _buildMobileActionItem(
                      icon: Icons.share_outlined,
                      label: 'Chia sẻ',
                      color: Colors.white,
                      onTap: () => _shareMovie(movie),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // Storyline / Content
                const Text(
                  'Nội dung phim',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  movie.content.isNotEmpty ? movie.content : 'Chưa có tóm tắt cho phim này.',
                  maxLines: _isDescriptionExpanded ? 100 : 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                    height: 1.5,
                  ),
                ),
                if (movie.content.length > 120) ...[
                  const SizedBox(height: 4),
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        _isDescriptionExpanded = !_isDescriptionExpanded;
                      });
                    },
                    child: Text(
                      _isDescriptionExpanded ? 'Thu gọn' : 'Xem thêm',
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 20),

                // Diễn viên & Nhân vật (TMDB Cast list with headshot avatars)
                CastListWidget(
                  tmdbCast: movie.tmdbCast,
                  fallbackActors: movie.actors,
                ),
                const SizedBox(height: 20),

                // Trọn bộ sưu tập / Franchise (Feature 3)
                if (movie.collectionId != null) ...[
                  CollectionWidget(
                    collectionId: movie.collectionId!,
                    collectionName: movie.collectionName ?? '',
                    currentMovieSlug: movie.slug,
                  ),
                  const SizedBox(height: 20),
                ],

                // Server Switcher
                if (movie.episodes.length > 1) ...[
                  const Text(
                    'Chọn máy chủ phát',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: movie.episodes.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, idx) {
                        final s = movie.episodes[idx];
                        final isSelected = _selectedServerIndex == idx;
                        return ChoiceChip(
                          label: Text(s.serverName),
                          selected: isSelected,
                          onSelected: (_) {
                            setState(() {
                              _selectedServerIndex = idx;
                            });
                          },
                          selectedColor: AppColors.primary,
                          backgroundColor: AppColors.surface,
                          labelStyle: TextStyle(
                            color: isSelected ? Colors.white : AppColors.textSecondary,
                            fontSize: 12,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                          ),
                          showCheckmark: false,
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 20),
                ],

                // Danh sách tập phim (Episodes List - Clean Responsive Grid)
                EpisodeGridWidget(
                  episodes: episodes,
                  currentEpisodeSlug: progress?.episodeSlug,
                  onEpisodeSelected: (ep) {
                    final isPlayingThis = progress?.episodeSlug == ep.slug;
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
                ),

                // Comments & International Reviews Section (Feature 7)
                const SizedBox(height: 28),
                Row(
                  children: [
                    GestureDetector(
                      onTap: () => setState(() => _selectedMobileFeedbackTab = 0),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: _selectedMobileFeedbackTab == 0 ? AppColors.primary : Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: _selectedMobileFeedbackTab == 0 ? AppColors.primary : Colors.white12,
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          'Bình luận Movix',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: _selectedMobileFeedbackTab == 0 ? FontWeight.bold : FontWeight.w500,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () => setState(() => _selectedMobileFeedbackTab = 1),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: _selectedMobileFeedbackTab == 1 ? AppColors.primary : AppColors.surfaceLight,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: _selectedMobileFeedbackTab == 1 ? AppColors.primary : AppColors.borderSubtle,
                            width: 0.8,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.star_rounded,
                              size: 14,
                              color: _selectedMobileFeedbackTab == 1 ? Colors.white : AppColors.star,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Đánh giá quốc tế (TMDb)',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: _selectedMobileFeedbackTab == 1 ? FontWeight.bold : FontWeight.w500,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (_selectedMobileFeedbackTab == 0)
                  MovieCommentsWidget(movieSlug: movie.slug)
                else
                  MovieReviewsWidget(movie: movie),

                // 5. Phim tương tự & Đề xuất (TMDb Smart Match)
                const SizedBox(height: 28),
                Row(
                  children: [
                    const Text(
                      'Phim tương tự',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.primaryMuted,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: AppColors.primaryBorder, width: 0.8),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.auto_awesome_rounded, color: AppColors.primaryLight, size: 11),
                          SizedBox(width: 3),
                          Text(
                            'TMDb',
                            style: TextStyle(
                              color: AppColors.primaryLight,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Consumer(
                  builder: (context, ref, _) {
                    final similarAsync = ref.watch(similarMoviesProvider(movie));
                    return similarAsync.when(
                      data: (movies) {
                        final filtered = movies.where((m) => m.slug != movie.slug).toList();
                        if (filtered.isEmpty) return const SizedBox.shrink();
                        return SizedBox(
                          height: 205,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            physics: const BouncingScrollPhysics(),
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) => const SizedBox(width: 12),
                            itemBuilder: (context, idx) {
                              return MovieCard(
                                movie: filtered[idx],
                                width: 115,
                                height: 160,
                              );
                            },
                          ),
                        );
                      },
                      loading: () => const MovieCarouselSkeleton(),
                      error: (_, __) => const SizedBox.shrink(),
                    );
                  },
                ),

                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ],
    ),
  );
  }

  Widget _buildTabletLandscapeContent(
    MovieDetail movie,
    MovieItem movieItem,
    List<EpisodeItem> episodes,
    WatchProgress? progress,
  ) {
    return PopScope(
      canPop: _viewMode == DetailViewMode.overview,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          setState(() {
            _viewMode = DetailViewMode.overview;
          });
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF0F1014),
        body: Stack(
          fit: StackFit.expand,
          children: [
            // 1. Hero Backdrop tràn viền toàn màn hình (Dưới cùng) độ nét cao chuẩn điện ảnh
            Positioned.fill(
              child: CachedPosterImage(
                imageUrl: movie.backdropUrl.isNotEmpty ? movie.backdropUrl : movie.verticalPosterUrl,
                fit: BoxFit.cover,
                alignment: const Alignment(0.15, -0.05),
                width: double.infinity,
                height: double.infinity,
              ),
            ),

            // 1.5. Lớp làm dịu ánh sáng toàn màn hình (Soft Dimmer 18% chống chói cho poster sáng/trắng)
            Positioned.fill(
              child: IgnorePointer(
                child: Container(
                  color: Colors.black.withValues(alpha: 0.18),
                ),
              ),
            ),

            // 2. Lớp LinearGradient ngang chuẩn Netflix (tối sâu bên trái, chuyển tiếp mượt mà và trong suốt sang bên phải)
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  decoration: BoxDecoration(
                    color: _viewMode == DetailViewMode.overview
                        ? Colors.transparent
                        : const Color(0xFF0F1014).withValues(alpha: 0.90),
                    gradient: _viewMode == DetailViewMode.overview
                        ? const LinearGradient(
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                            colors: [
                              Color(0xF60F1014), // 96% ở mép trái
                              Color(0xEE0F1014), // 93% dưới cột trái
                              Color(0xBD0F1014), // 74% ở giữa (backdrop nhân vật hiện rõ nét nhưng dịu mắt)
                              Color(0xCC0F1014), // 80% chuyển sang cột phải
                              Color(0xDE0F1014), // 87% ở mép phải (nền tối êm dịu cho danh sách tập)
                            ],
                            stops: [0.0, 0.35, 0.52, 0.75, 1.0],
                          )
                        : null,
                  ),
                ),
              ),
            ),

            // 3. Lớp LinearGradient dọc mờ nhẹ từ đỉnh và đáy (Vignette cinematic)
            if (_viewMode == DetailViewMode.overview)
              Positioned.fill(
                child: IgnorePointer(
                  child: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x800F1014), // Mờ nhẹ ở đỉnh (50%)
                          Colors.transparent,
                          Color(0xB30F1014), // Mờ nhẹ ở đáy (70%)
                        ],
                        stops: [0.0, 0.25, 1.0],
                      ),
                    ),
                  ),
                ),
              ),

            // 4. Lớp chứa nội dung chữ và nút bấm (Nằm trên cùng)
            SafeArea(
              child: Column(
                children: [
                  _buildTopNavBar(context),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      child: _buildCurrentStateView(movie, movieItem, episodes, progress),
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
