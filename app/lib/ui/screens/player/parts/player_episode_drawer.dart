// ignore_for_file: invalid_use_of_protected_member
part of '../player_screen.dart';

extension _PlayerEpisodeDrawer on _PlayerScreenState {
  // Slide-in Episode Drawer on demand for TV / Tablet Landscape
  Widget _buildEpisodeDrawer() {
    const chunkSize = 20;
    final totalChunks = (_currentEpisodeList.length / chunkSize).ceil();
    final currentChunk = _drawerChunkIndex.clamp(0, totalChunks > 0 ? totalChunks - 1 : 0);
    final startIndex = currentChunk * chunkSize;
    final endIndex = (startIndex + chunkSize).clamp(0, _currentEpisodeList.length);
    final displayedEpisodes = _currentEpisodeList.sublist(startIndex, endIndex);

    final curEpIdx = displayedEpisodes.indexWhere((e) => e.slug == _currentEpisode.slug);
    final initialOffset = (curEpIdx > 3) ? (curEpIdx - 2) * 52.0 : 0.0;

    return Stack(
      children: [
        // Barrier
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _showEpisodeDrawer = false),
          child: Container(
            color: Colors.black.withValues(alpha: 0.5),
          ),
        ),

        // Slide-in Panel from right
        Positioned(
          top: 0,
          bottom: 0,
          right: 0,
          width: 360,
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xF20F1014),
              border: const Border(
                left: BorderSide(color: Color(0x33FFFFFF), width: 1),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.8),
                  blurRadius: 20,
                  offset: const Offset(-5, 0),
                ),
              ],
            ),
            child: SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Danh sách tập (${_currentEpisodeList.length} tập)',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 20),
                          onPressed: () => setState(() => _showEpisodeDrawer = false),
                        ),
                      ],
                    ),
                  ),

                  // Range tabs
                  if (totalChunks > 1)
                    Padding(
                      padding: const EdgeInsets.only(left: 14, right: 14, bottom: 8),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        child: Row(
                          children: List.generate(totalChunks, (c) {
                            final isChunkSelected = c == currentChunk;
                            final cStart = c * chunkSize + 1;
                            final cEnd = ((c + 1) * chunkSize).clamp(1, _currentEpisodeList.length);
                            return Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: InkWell(
                                onTap: () => setState(() => _drawerChunkIndex = c),
                                borderRadius: BorderRadius.circular(6),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: isChunkSelected ? Colors.white : const Color(0x2EFFFFFF),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'Tập $cStart - $cEnd',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: isChunkSelected ? FontWeight.bold : FontWeight.normal,
                                      color: isChunkSelected ? Colors.black : Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                    ),

                  const Divider(color: Color(0x1FFFFFFF), height: 1),

                  // Episodes list
                  Expanded(
                    child: ListView.separated(
                      controller: ScrollController(initialScrollOffset: initialOffset),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      physics: const BouncingScrollPhysics(),
                      itemCount: displayedEpisodes.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, idx) {
                        final ep = displayedEpisodes[idx];
                        final isPlayingThis = ep.slug == _currentEpisode.slug;
                        final cleanName = ep.name.trim();
                        final epTitle = cleanName.toLowerCase().startsWith('tập') ? cleanName : 'Tập $cleanName';

                        return InkWell(
                          onTap: () {
                            _switchEpisode(ep);
                            setState(() => _showEpisodeDrawer = false);
                          },
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: isPlayingThis
                                  ? AppColors.primaryMuted
                                  : AppColors.surfaceLight.withValues(alpha: 0.6),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: isPlayingThis ? AppColors.primary : Colors.transparent,
                                width: 1.2,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  isPlayingThis ? Icons.play_arrow_rounded : Icons.play_circle_outline_rounded,
                                  color: isPlayingThis ? AppColors.primary : AppColors.textSecondary,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    epTitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: isPlayingThis ? AppColors.primaryLight : AppColors.textPrimary,
                                      fontSize: 13.5,
                                      fontWeight: isPlayingThis ? FontWeight.bold : FontWeight.w500,
                                    ),
                                  ),
                                ),
                                if (isPlayingThis)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppColors.primary,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: const Text(
                                      'ĐANG PHÁT',
                                      style: TextStyle(color: Colors.white, fontSize: 8.5, fontWeight: FontWeight.bold),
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
            ),
          ),
        ),
      ],
    );
  }
}
