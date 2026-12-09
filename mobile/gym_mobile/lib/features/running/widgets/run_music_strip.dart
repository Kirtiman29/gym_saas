import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/database/hive_service.dart';
import '../../../core/services/music_bridge_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/aurum_card.dart';

/// Minimal Obsidian Aurum Run Music Strip for browsing local phone songs and
/// controlling installed music players (Spotify, YT Music, OEM local players)
/// in the background right from RunningScreen.
class RunMusicStrip extends StatelessWidget {
  const RunMusicStrip({super.key});

  @override
  Widget build(BuildContext context) {
    if (!MusicBridgeService.isPlatformSupported) {
      return const SizedBox.shrink();
    }
    return AnimatedBuilder(
      animation: Listenable.merge([
        MusicBridgeService.nowPlaying,
        MusicBridgeService.connectedApp,
        MusicBridgeService.hasNotificationAccess,
      ]),
      builder: (context, _) {
        final track = MusicBridgeService.nowPlaying.value;
        final connected = MusicBridgeService.connectedApp.value;
        final hasAccess = MusicBridgeService.hasNotificationAccess.value;
        final hasSession = track?.hasActiveSession ?? false;

        if (connected == null && !hasSession) {
          return _buildConnectPrompt(context);
        }

        return _buildMiniPlayer(
          context: context,
          track: track,
          connected: connected,
          hasAccess: hasAccess,
        );
      },
    );
  }

  Widget _buildConnectPrompt(BuildContext context) {
    return GestureDetector(
      onTap: () => _showMusicCompanionSheet(context, initialTab: 1),
      child: AurumCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        borderColor: AppColors.cardBorder,
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.cardHigh,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.borderGold),
              ),
              child: const Icon(LucideIcons.music, size: 18, color: AppColors.gold),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Run Soundtrack',
                    style: AppTypography.bodyMd.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Connect phone library, Spotify or local player',
                    style: AppTypography.bodySm.copyWith(fontSize: 11),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.cardHigh,
                borderRadius: BorderRadius.circular(9999),
                border: Border.all(color: AppColors.gold.withValues(alpha: 0.7)),
              ),
              child: Text(
                'Connect',
                style: AppTypography.labelSm.copyWith(
                  color: AppColors.gold,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMiniPlayer({
    required BuildContext context,
    required NowPlayingTrack? track,
    required Map<String, String>? connected,
    required bool hasAccess,
  }) {
    final appName = track?.appName ?? connected?['app_name'] ?? 'Music';
    final pkg = track?.packageName ?? connected?['package_name'];
    final isLocalLib = pkg == MusicBridgeService.localLibraryPackage;
    final needsWake = (track?.needsAppWake ?? false) && !isLocalLib && pkg != null;
    final title = (track?.title != null && track!.title!.trim().isNotEmpty)
        ? track.title!
        : '$appName Ready';
    final subtitle = needsWake
        ? 'Start a song in $appName once, then control here'
        : ((track?.artist != null && track!.artist!.trim().isNotEmpty)
            ? '${track.artist} • $appName'
            : (isLocalLib
                ? 'Tap to browse phone songs'
                : (hasAccess
                    ? 'Tap ▶ to play • Tap for library'
                    : 'Allow Notification Access in ⚙ for live control')));
    final isPlaying = track?.isPlaying ?? false;

    return AurumCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      borderColor: isPlaying ? AppColors.gold.withValues(alpha: 0.55) : AppColors.cardBorder,
      child: Row(
        children: [
          // Artwork / Library Trigger (never leaves app)
          GestureDetector(
            onTap: () => _showMusicCompanionSheet(context, initialTab: 0),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.cardHigh,
                  border: Border.all(color: AppColors.borderGold),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: track?.albumArtBytes != null
                    ? Image.memory(track!.albumArtBytes!, fit: BoxFit.cover)
                    : Icon(
                        isPlaying ? LucideIcons.disc3 : LucideIcons.music,
                        size: 18,
                        color: AppColors.gold,
                      ),
              ),
            ),
          ),
          const SizedBox(width: 10),

          // Track Info (tapping opens Library & Apps sheet)
          Expanded(
            child: GestureDetector(
              onTap: () => _showMusicCompanionSheet(context, initialTab: 0),
              behavior: HitTestBehavior.opaque,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodyMd.copyWith(
                      color: AppColors.textPrimary,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodySm.copyWith(
                      fontSize: 11,
                      color: isPlaying
                          ? AppColors.gold
                          : (needsWake ? AppColors.gold : AppColors.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 4),

          if (needsWake) ...[
            GestureDetector(
              key: const Key('music_open_app_button'),
              onTap: () => MusicBridgeService.openMusicApp(pkg),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.gold,
                  borderRadius: BorderRadius.circular(9999),
                ),
                child: Text(
                  'Open',
                  style: AppTypography.labelSm.copyWith(
                    color: Colors.black,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
          ] else ...[
            // Thumb-friendly In-App Background Playback Controls
            _ControlIconButton(
              key: const Key('music_prev_button'),
              icon: LucideIcons.skipBack,
              tooltip: 'Previous track',
              onTap: MusicBridgeService.previous,
            ),
            const SizedBox(width: 2),
            Tooltip(
              message: isPlaying ? 'Pause music' : 'Play music',
              child: GestureDetector(
                key: const Key('music_play_pause_button'),
                onTap: MusicBridgeService.playPause,
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: const BoxDecoration(
                    color: AppColors.gold,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isPlaying ? LucideIcons.pause : LucideIcons.play,
                    size: 17,
                    color: Colors.black,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 2),
            _ControlIconButton(
              key: const Key('music_next_button'),
              icon: LucideIcons.skipForward,
              tooltip: 'Next track',
              onTap: MusicBridgeService.next,
            ),
          ],
          _ControlIconButton(
            key: const Key('music_settings_button'),
            icon: LucideIcons.listMusic,
            tooltip: 'Music library & apps',
            size: 16,
            onTap: () => _showMusicCompanionSheet(context, initialTab: 0),
          ),
        ],
      ),
    );
  }

  void _showMusicCompanionSheet(BuildContext context, {required int initialTab}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.canvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        side: BorderSide(color: AppColors.cardBorder, width: 1),
      ),
      builder: (_) => _RunMusicCompanionSheet(initialTab: initialTab),
    );
  }
}

class _ControlIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final double size;

  const _ControlIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.size = 17,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9999),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(icon, size: size, color: AppColors.textPrimary),
        ),
      ),
    );
  }
}

class _RunMusicCompanionSheet extends StatefulWidget {
  final int initialTab;

  const _RunMusicCompanionSheet({required this.initialTab});

  @override
  State<_RunMusicCompanionSheet> createState() => _RunMusicCompanionSheetState();
}

class _RunMusicCompanionSheetState extends State<_RunMusicCompanionSheet> {
  late int _tabIndex; // 0 = Library, 1 = Apps
  late bool _autoPlayOnRun;
  late Future<List<InstalledMusicApp>> _appsFuture;

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _loadingLibrary = true;
  bool _hasAudioPermission = false;
  List<MusicLibrarySong> _localSongs = const [];
  List<MusicLibrarySong> _queueItems = const [];

  @override
  void initState() {
    super.initState();
    _tabIndex = widget.initialTab;
    _autoPlayOnRun = HiveService.isAutoPlayMusicOnRun();
    _appsFuture = MusicBridgeService.getInstalledMusicApps();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) MusicBridgeService.refreshState();
    });
    _loadLibraryData(showSpinner: false);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadLibraryData({bool showSpinner = true}) async {
    if (showSpinner && mounted) {
      setState(() => _loadingLibrary = true);
    }
    final queue = await MusicBridgeService.getQueueItems();
    final hasPerm = await MusicBridgeService.hasAudioLibraryPermission();
    List<MusicLibrarySong> songs = const [];
    if (hasPerm) {
      songs = await MusicBridgeService.getLocalSongs();
    }
    if (!mounted) return;
    setState(() {
      _queueItems = queue;
      _hasAudioPermission = hasPerm;
      _localSongs = songs;
      _loadingLibrary = false;
    });
  }

  Future<void> _requestAudioAccessAndLoad() async {
    final granted = await MusicBridgeService.ensureAudioLibraryPermission();
    if (!mounted) return;
    if (granted) {
      await _loadLibraryData();
    } else {
      setState(() => _hasAudioPermission = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final connected = MusicBridgeService.connectedApp.value;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              const Icon(LucideIcons.music, size: 18, color: AppColors.gold),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Run Music Companion', style: AppTypography.headlineSm),
              ),
              if (connected != null)
                TextButton(
                  onPressed: () async {
                    await MusicBridgeService.disconnectApp();
                    if (context.mounted) Navigator.of(context).pop();
                  },
                  child: const Text(
                    'Disconnect',
                    style: TextStyle(color: AppColors.crimson, fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),

          // 2-Tab Segmented Switch (LIBRARY | APPS)
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Row(
              children: [
                _SheetTabChip(
                  label: 'LIBRARY',
                  icon: LucideIcons.listMusic,
                  selected: _tabIndex == 0,
                  onTap: () => setState(() => _tabIndex = 0),
                ),
                _SheetTabChip(
                  label: 'APPS & SETTINGS',
                  icon: LucideIcons.smartphone,
                  selected: _tabIndex == 1,
                  onTap: () => setState(() => _tabIndex = 1),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          if (_tabIndex == 0) _buildLibraryTab(connected) else _buildAppsTab(connected),
        ],
      ),
    );
  }

  Widget _buildLibraryTab(Map<String, String>? connected) {
    final q = _searchQuery.trim().toLowerCase();
    final filteredSongs = q.isEmpty
        ? _localSongs
        : _localSongs
            .where((s) =>
                s.title.toLowerCase().contains(q) || s.artist.toLowerCase().contains(q))
            .toList();
    final filteredQueue = q.isEmpty
        ? _queueItems
        : _queueItems
            .where((s) =>
                s.title.toLowerCase().contains(q) || s.artist.toLowerCase().contains(q))
            .toList();

    final activeTitle = MusicBridgeService.nowPlaying.value?.title;
    final activeAppName = connected?['app_name'] ?? 'Connected App';

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Search Box
        TextField(
          controller: _searchController,
          onChanged: (v) => setState(() => _searchQuery = v),
          style: AppTypography.bodyMd.copyWith(color: AppColors.textPrimary, fontSize: 13),
          decoration: InputDecoration(
            hintText: 'Search songs or artists...',
            hintStyle: AppTypography.bodySm.copyWith(color: AppColors.textMuted),
            prefixIcon: const Icon(LucideIcons.search, size: 16, color: AppColors.textSecondary),
            isDense: true,
            filled: true,
            fillColor: AppColors.surface,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.cardBorder),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.cardBorder),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.gold),
            ),
          ),
        ),
        const SizedBox(height: 12),

        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 330),
          child: _loadingLibrary
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(child: CircularProgressIndicator(color: AppColors.gold)),
                )
              : ListView(
                  shrinkWrap: true,
                  children: [
                    // 1. Connected App Queue (when exposed by MediaSession)
                    if (filteredQueue.isNotEmpty) ...[
                      Text('UP NEXT IN ${activeAppName.toUpperCase()}', style: AppTypography.labelSm),
                      const SizedBox(height: 8),
                      ...filteredQueue.map((item) {
                        final isCurrent = activeTitle == item.title;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _SongRowTile(
                            song: item,
                            isCurrent: isCurrent,
                            onTap: () async {
                              await MusicBridgeService.skipToQueueItem(item.id);
                              if (mounted) Navigator.of(context).pop();
                            },
                          ),
                        );
                      }),
                      const SizedBox(height: 10),
                    ],

                    // 2. Phone Local Music Library
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('PHONE MUSIC LIBRARY', style: AppTypography.labelSm),
                        if (_hasAudioPermission)
                          Text(
                            '${filteredSongs.length} songs',
                            style: AppTypography.bodySm.copyWith(fontSize: 10.5),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    if (!_hasAudioPermission)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.card,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.borderGold),
                        ),
                        child: Row(
                          children: [
                            const Icon(LucideIcons.disc3, size: 20, color: AppColors.gold),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Load Phone Music Library',
                                    style: AppTypography.labelMd.copyWith(color: AppColors.textPrimary),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Allow audio access to browse & play local songs right inside Ruvanta.',
                                    style: AppTypography.bodySm.copyWith(fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                minimumSize: Size.zero,
                              ),
                              onPressed: _requestAudioAccessAndLoad,
                              child: const Text('Load', style: TextStyle(fontSize: 12)),
                            ),
                          ],
                        ),
                      )
                    else if (filteredSongs.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.card,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.cardBorder),
                        ),
                        child: Text(
                          q.isEmpty
                              ? 'No local audio files found on this device. Connect Spotify or your player from Apps & Settings.'
                              : 'No songs matching "$_searchQuery".',
                          style: AppTypography.bodySm,
                        ),
                      )
                    else
                      ...filteredSongs.map((song) {
                        final isCurrent = activeTitle == song.title;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _SongRowTile(
                            song: song,
                            isCurrent: isCurrent,
                            onTap: () async {
                              await MusicBridgeService.playLocalSong(song);
                              if (mounted) Navigator.of(context).pop();
                            },
                          ),
                        );
                      }),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildAppsTab(Map<String, String>? connected) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Live Track & Background Control Permission Prompt
        ValueListenableBuilder<bool>(
          valueListenable: MusicBridgeService.hasNotificationAccess,
          builder: (context, granted, _) {
            if (granted) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.card,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.borderGold),
                ),
                child: Row(
                  children: [
                    const Icon(LucideIcons.radio, size: 18, color: AppColors.gold),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Enable Background Control & Song Info',
                            style: AppTypography.labelMd.copyWith(color: AppColors.gold, fontSize: 12),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Allow Notification Access so Ruvanta shows live songs, queue & controls playback without opening Spotify.',
                            style: AppTypography.bodySm.copyWith(fontSize: 10.5),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: MusicBridgeService.openNotificationAccessSettings,
                      child: const Text(
                        'Allow',
                        style: TextStyle(color: AppColors.gold, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),

        // Auto-Play on Start Run Toggle
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Row(
            children: [
              const Icon(LucideIcons.zap, size: 16, color: AppColors.emeraldBright),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Auto-Play on Start Run', style: AppTypography.labelMd.copyWith(fontSize: 12.5)),
                    Text(
                      'Resume music in background when you tap Start Run',
                      style: AppTypography.bodySm.copyWith(fontSize: 10.5),
                    ),
                  ],
                ),
              ),
              Switch.adaptive(
                value: _autoPlayOnRun,
                activeThumbColor: AppColors.gold,
                activeTrackColor: AppColors.gold.withValues(alpha: 0.4),
                onChanged: (val) async {
                  setState(() => _autoPlayOnRun = val);
                  await HiveService.setAutoPlayMusicOnRun(val);
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        Text('SELECT MUSIC SOURCE', style: AppTypography.labelSm),
        const SizedBox(height: 8),

        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 240),
          child: FutureBuilder<List<InstalledMusicApp>>(
            future: _appsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Center(child: CircularProgressIndicator(color: AppColors.gold)),
                );
              }

              final externalApps = snapshot.data ?? const [];
              final builtInLocal = const InstalledMusicApp(
                packageName: MusicBridgeService.localLibraryPackage,
                appName: MusicBridgeService.localLibraryAppName,
              );
              final allChoices = [builtInLocal, ...externalApps];

              return ListView.separated(
                shrinkWrap: true,
                itemCount: allChoices.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final app = allChoices[index];
                  final isLocal = app.packageName == MusicBridgeService.localLibraryPackage;
                  final isSelected = connected?['package_name'] == app.packageName;

                  return InkWell(
                    onTap: () async {
                      await MusicBridgeService.connectApp(app, launchApp: false);
                      if (isLocal) {
                        if (!_hasAudioPermission) {
                          await _requestAudioAccessAndLoad();
                        }
                        if (mounted) {
                          setState(() => _tabIndex = 0);
                        }
                      } else if (context.mounted) {
                        Navigator.of(context).pop();
                      }
                    },
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.card,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected ? AppColors.gold : AppColors.cardBorder,
                        ),
                      ),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: SizedBox(
                              width: 32,
                              height: 32,
                              child: app.iconBytes != null
                                  ? Image.memory(app.iconBytes!, fit: BoxFit.cover)
                                  : Container(
                                      color: AppColors.cardHigh,
                                      child: Icon(
                                        isLocal ? LucideIcons.disc3 : LucideIcons.music,
                                        size: 16,
                                        color: AppColors.gold,
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  app.appName,
                                  style: AppTypography.bodyMd.copyWith(
                                    color: AppColors.textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (isLocal)
                                  Text(
                                    'Play MP3s stored on phone inside Ruvanta',
                                    style: AppTypography.bodySm.copyWith(fontSize: 10),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                              ],
                            ),
                          ),
                          if (isSelected)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppColors.gold.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(9999),
                              ),
                              child: Text(
                                'CONNECTED',
                                style: AppTypography.labelSm.copyWith(color: AppColors.gold, fontSize: 9),
                              ),
                            )
                          else if (!isLocal)
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                              tooltip: 'Open ${app.appName}',
                              onPressed: () => MusicBridgeService.openMusicApp(app.packageName),
                              icon: const Icon(LucideIcons.externalLink, size: 15, color: AppColors.textSecondary),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _SheetTabChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _SheetTabChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected ? AppColors.gold : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 13, color: selected ? Colors.black : AppColors.textSecondary),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: selected ? Colors.black : AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SongRowTile extends StatelessWidget {
  final MusicLibrarySong song;
  final bool isCurrent;
  final VoidCallback onTap;

  const _SongRowTile({
    required this.song,
    required this.isCurrent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isCurrent ? AppColors.gold : AppColors.cardBorder,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: isCurrent ? AppColors.gold : AppColors.cardHigh,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                isCurrent ? LucideIcons.volume2 : LucideIcons.play,
                size: 15,
                color: isCurrent ? Colors.black : AppColors.gold,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    song.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodyMd.copyWith(
                      color: isCurrent ? AppColors.gold : AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  if (song.artist.isNotEmpty) ...[
                    const SizedBox(height: 1),
                    Text(
                      song.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodySm.copyWith(fontSize: 11),
                    ),
                  ],
                ],
              ),
            ),
            if (song.formattedDuration.isNotEmpty) ...[
              const SizedBox(width: 8),
              Text(
                song.formattedDuration,
                style: AppTypography.bodySm.copyWith(fontSize: 11),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
