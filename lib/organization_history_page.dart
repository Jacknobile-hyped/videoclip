import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:ui';
import 'dart:math' as math;
import 'dart:async';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:video_player/video_player.dart';
import 'services/firebase_job_service.dart';
import 'services/swiftia_service.dart';

class OrganizationHistoryPage extends StatefulWidget {
  final String organizationId; // Admin UID that identifies the organization

  const OrganizationHistoryPage({super.key, required this.organizationId});

  @override
  State<OrganizationHistoryPage> createState() => _OrganizationHistoryPageState();
}

class _OrganizationHistoryPageState extends State<OrganizationHistoryPage> with TickerProviderStateMixin {
  final DatabaseReference _database = FirebaseDatabase.instance.ref();

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  
  // Calendar related variables
  DateTime _focusedDay = DateTime.now();
  DateTime _selectedDay = DateTime.now();
  
  // Variabile per il controllo della visibilità del selettore settimanale
  bool _isWeekSelectorVisible = true;
  
  // Animation controllers
  late AnimationController _fadeController;
  late AnimationController _slideController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  
  // Firebase and data variables
  List<Map<String, dynamic>> _jobs = [];
  Map<DateTime, List<Map<String, dynamic>>> _jobsByDate = {};
  bool _isLoading = true;
  Map<String, VideoPlayerController> _videoControllers = {};
  Map<String, bool> _videoInitialized = {};
  
  // Video play state management
  Map<String, bool> _videoPlayingState = {};
  Map<String, bool> _showPauseIcon = {};
  
  // API status checking variables
  Map<String, bool> _jobStatusChecked = {};
  Timer? _statusCheckTimer;
  
  // Pagination variables
  int _currentPage = 1;
  static const int _jobsPerPage = 3;
  bool _hasMoreJobs = true;
  bool _isLoadingMore = false;

  @override
  void initState() {
    super.initState();
    _initializeAnimations();
    _loadJobs();
    _startStatusChecking();
  }

  void _initializeAnimations() {
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    
    _slideController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    
    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOut,
    ));
    
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _slideController,
      curve: Curves.easeOutCubic,
    ));
    
    _fadeController.forward();
    _slideController.forward();
  }

  Future<void> _loadJobs() async {
    try {
      setState(() {
        _isLoading = true;
        _currentPage = 1;
        _hasMoreJobs = true;
      });

      // Get all organization member IDs from: users/users/{organizationId}/organizations/members
      final membersRef = _database
          .child('users')
          .child('users')
          .child(widget.organizationId)
          .child('organizations')
          .child('members');

      final membersSnapshot = await membersRef.get();
      final List<String> memberIds = [];
      if (membersSnapshot.exists && membersSnapshot.value is Map) {
        final Map<dynamic, dynamic> membersData = membersSnapshot.value as Map<dynamic, dynamic>;
        for (final entry in membersData.entries) {
          final memberId = entry.key?.toString();
          if (memberId != null && memberId.isNotEmpty) {
            memberIds.add(memberId);
          }
        }
      }

      // Fallback: if no members found, still try to include the organization admin itself
      if (memberIds.isEmpty) {
        memberIds.add(widget.organizationId);
      }

      // Fetch jobs for all members in parallel
      final futures = memberIds.map((uid) => FirebaseJobService.getJobsForUserId(uid)).toList();
      final results = await Future.wait(futures);

      // Flatten and tag with owner id if missing
      final List<Map<String, dynamic>> allJobs = [];
      for (int i = 0; i < results.length; i++) {
        final uid = memberIds[i];
        for (final job in results[i]) {
          if (!job.containsKey('owner_user_id')) {
            job['owner_user_id'] = uid;
          }
          allJobs.add(job);
        }
      }

      // Group by date
      final Map<DateTime, List<Map<String, dynamic>>> jobsByDate = {};
      for (final job in allJobs) {
        final createdDate = job['created_date'] as String? ?? '';
        if (createdDate.isNotEmpty) {
          try {
            final date = DateTime.parse(createdDate);
            final dateOnly = DateTime(date.year, date.month, date.day);
            jobsByDate.putIfAbsent(dateOnly, () => []);
            jobsByDate[dateOnly]!.add(job);
          } catch (_) {}
        }
      }

      setState(() {
        _jobs = allJobs;
        _jobsByDate = jobsByDate;
        _isLoading = false;
      });

      // Immediately check statuses for ongoing jobs across members
      _checkJobStatuses();

    } catch (e) {
      print('[OrganizationHistoryPage] Error loading org jobs: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  // Ricarica i job per il giorno selezionato (per aggiornare i conteggi)
  Future<void> _loadJobsForSelectedDay() async {
    setState(() {
      _currentPage = 1;
      _hasMoreJobs = true;
    });
  }

  // Carica più job per la paginazione
  Future<void> _loadMoreJobs() async {
    if (_isLoadingMore || !_hasMoreJobs) return;
    
    setState(() {
      _isLoadingMore = true;
    });

    try {
      await Future.delayed(const Duration(milliseconds: 500));
      if (mounted) {
        setState(() {
          _currentPage++;
        });
      }
    } catch (e) {
      print('Error loading more jobs: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading more jobs: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingMore = false;
        });
      }
    }
  }

  // Avvia il controllo periodico dello status dei job
  void _startStatusChecking() {
    _statusCheckTimer = Timer.periodic(const Duration(seconds: 10), (timer) {
      _checkJobStatuses();
    });
  }

  // Controlla lo status di tutti i job in corso (per tutti i membri)
  Future<void> _checkJobStatuses() async {
    try {
      // Trova tutti i job che sono in PROCESSING o RENDERING
      final processingJobs = _jobs.where((job) {
        final status = job['status'] as String? ?? '';
        return status == 'PROCESSING' || status == 'RENDERING';
      }).toList();

      if (processingJobs.isEmpty) return;

      print('[OrganizationHistoryPage] Checking status for ${processingJobs.length} jobs');

      for (final job in processingJobs) {
        final jobId = job['job_id'] as String?;
        final ownerUserId = job['owner_user_id'] as String?;
        if (jobId == null || ownerUserId == null) continue;

        try {
          final apiStatus = await SwiftiaService.getJobStatus(jobId);
          final newStatus = apiStatus['status'] as String? ?? 'UNKNOWN';
          final currentStatus = job['status'] as String? ?? '';

          if (newStatus != currentStatus) {
            await _updateJobStatusForOwner(job, apiStatus, ownerUserId);
          }

          if (newStatus == 'COMPLETED') {
            await _checkRenderStatusForOwner(job, apiStatus, ownerUserId);
          }
        } catch (e) {
          print('[OrganizationHistoryPage] Error checking status for job $jobId: $e');
        }

        await Future.delayed(const Duration(milliseconds: 500));
      }
    } catch (e) {
      print('[OrganizationHistoryPage] Error in status checking: $e');
    }
  }

  // Aggiorna lo status di un job in Firebase per l'owner specifico
  Future<void> _updateJobStatusForOwner(Map<String, dynamic> job, Map<String, dynamic> apiStatus, String ownerUserId) async {
    try {
      final jobId = job['job_id'] as String?;
      if (jobId == null) return;

      final newStatus = apiStatus['status'] as String? ?? 'UNKNOWN';
      final shorts = apiStatus['data']?['shorts'] as List? ?? [];
      final cost = apiStatus['cost'] as double? ?? 0.0;

      final updateData = {
        'status': newStatus,
        'updated_at': ServerValue.timestamp,
        'updated_date': DateTime.now().toIso8601String(),
        'cost': cost,
      };

      if (shorts.isNotEmpty) {
        final shortsMap = <String, Map<String, dynamic>>{};
        for (int i = 0; i < shorts.length; i++) {
          final short = shorts[i] as Map<String, dynamic>;
          shortsMap[i.toString()] = {
            'id': short['id'] ?? i,
            'title': short['title'] ?? 'Short ${i + 1}',
            'start_time': short['startTime'] ?? 0.0,
            'end_time': short['endTime'] ?? 0.0,
            'duration': _calculateDuration(short['startTime'], short['endTime']),
            'text': short['text'] ?? '',
            'preview_url': short['cropFileUrl'] ?? '',
            'reason': short['reason'] ?? '',
          };
        }
        updateData['shorts'] = shortsMap;
        updateData['shorts_count'] = shorts.length;
      }

      await FirebaseJobService.updateJobStatusForUser(
        userId: ownerUserId,
        jobId: jobId,
        status: newStatus,
        shorts: shorts.cast<Map<String, dynamic>>(),
        cost: cost,
      );

      // Aggiorna localmente
      setState(() {
        final jobIndex = _jobs.indexWhere((j) => j['job_id'] == jobId && j['owner_user_id'] == ownerUserId);
        if (jobIndex != -1) {
          _jobs[jobIndex] = {..._jobs[jobIndex], ...updateData};
          _updateJobsByDate();
        }
      });
    } catch (e) {
      print('[OrganizationHistoryPage] Error updating job status: $e');
    }
  }

  // Controlla lo status del rendering per un job completato (owner specifico)
  Future<void> _checkRenderStatusForOwner(Map<String, dynamic> job, Map<String, dynamic> apiStatus, String ownerUserId) async {
    try {
      final renderId = job['render_id'] as String?;
      if (renderId == null) return;

      final renderStatus = await SwiftiaService.getRenderStatus(renderId);
      final renderType = renderStatus['type'] as String? ?? '';

      if (renderType == 'done') {
        final renderUrl = renderStatus['url'] as String? ?? '';
        final renderSize = renderStatus['size'] as int? ?? 0;

        await FirebaseJobService.updateJobStatusForUser(
          userId: ownerUserId,
          jobId: job['job_id'],
          status: 'COMPLETED',
          renderId: renderId,
          renderStatus: 'COMPLETED',
          renderUrl: renderUrl,
          renderSize: renderSize,
        );

        setState(() {
          final jobIndex = _jobs.indexWhere((j) => j['job_id'] == job['job_id'] && j['owner_user_id'] == ownerUserId);
          if (jobIndex != -1) {
            _jobs[jobIndex]['render_status'] = 'COMPLETED';
            _jobs[jobIndex]['render_url'] = renderUrl;
            _jobs[jobIndex]['render_size'] = renderSize;
            _updateJobsByDate();
          }
        });

        print('[OrganizationHistoryPage] Render completed for job ${job['job_id']}');
      } else if (renderType == 'failed') {
        await FirebaseJobService.updateJobStatusForUser(
          userId: ownerUserId,
          jobId: job['job_id'],
          status: 'COMPLETED',
          renderId: renderId,
          renderStatus: 'FAILED',
        );

        print('[OrganizationHistoryPage] Render failed for job ${job['job_id']}');
      }
    } catch (e) {
      print('[OrganizationHistoryPage] Error checking render status: $e');
    }
  }

  // Aggiorna _jobsByDate dopo le modifiche
  void _updateJobsByDate() {
    final Map<DateTime, List<Map<String, dynamic>>> jobsByDate = {};
    for (final job in _jobs) {
      final createdDate = job['created_date'] as String? ?? '';
      if (createdDate.isNotEmpty) {
        try {
          final date = DateTime.parse(createdDate);
          final dateOnly = DateTime(date.year, date.month, date.day);
          jobsByDate.putIfAbsent(dateOnly, () => []);
          jobsByDate[dateOnly]!.add(job);
        } catch (_) {}
      }
    }
    _jobsByDate = jobsByDate;
  }

  // Calcola la durata di un short (helper locale per UI update map)
  int _calculateDuration(dynamic startTime, dynamic endTime) {
    try {
      final start = startTime is int ? startTime.toDouble() : double.tryParse(startTime.toString()) ?? 0.0;
      final end = endTime is int ? endTime.toDouble() : double.tryParse(endTime.toString()) ?? 0.0;
      final duration = end - start;
      return duration > 0 ? duration.round() : 0;
    } catch (e) {
      return 0;
    }
  }

  // Inizializza un video player per un short
  Future<void> _initializeVideoPlayer(String shortId, String previewUrl) async {
    if (previewUrl.isEmpty) return;
    if (_videoControllers.containsKey(shortId)) return;

    try {
      final controller = VideoPlayerController.networkUrl(
        Uri.parse(previewUrl),
        videoPlayerOptions: VideoPlayerOptions(
          mixWithOthers: false,
          allowBackgroundPlayback: false,
        ),
      );

      await controller.initialize().timeout(
        Duration(seconds: 10),
        onTimeout: () {
          print('Video initialization timeout for $shortId');
          throw TimeoutException('Video initialization timeout', Duration(seconds: 10));
        },
      );

      if (!controller.value.isInitialized) {
        print('Video controller not properly initialized for $shortId');
        controller.dispose();
        return;
      }

      controller.setLooping(true);

      controller.addListener(() {
        if (mounted) {
          try {
            setState(() {
              _videoPlayingState[shortId] = controller.value.isPlaying;
              if (controller.value.isPlaying) {
                _showPauseIcon[shortId] = false;
              }
            });
          } catch (e) {
            print('Error updating video state for $shortId: $e');
          }
        }
      });

      setState(() {
        _videoControllers[shortId] = controller;
        _videoInitialized[shortId] = true;
      });
    } catch (e) {
      print('Error initializing video for short $shortId: $e');
      if (_videoControllers.containsKey(shortId)) {
        _videoControllers[shortId]?.dispose();
        _videoControllers.remove(shortId);
      }
      _videoInitialized.remove(shortId);
      _videoPlayingState.remove(shortId);
      _showPauseIcon.remove(shortId);
    }
  }

  // Dispose di un video player specifico
  void _disposeVideoPlayer(String shortId) {
    if (_videoControllers.containsKey(shortId)) {
      _videoControllers[shortId]!.dispose();
      _videoControllers.remove(shortId);
      _videoInitialized.remove(shortId);
      _videoPlayingState.remove(shortId);
      _showPauseIcon.remove(shortId);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _fadeController.dispose();
    _slideController.dispose();
    _statusCheckTimer?.cancel();
    for (var controller in _videoControllers.values) {
      controller.dispose();
    }
    _videoControllers.clear();
    _videoPlayingState.clear();
    _showPauseIcon.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    
    return Theme(
      data: Theme.of(context).copyWith(
        brightness: theme.brightness,
        scaffoldBackgroundColor: theme.brightness == Brightness.dark 
            ? const Color(0xFF121212) 
            : Colors.white,
        cardColor: theme.brightness == Brightness.dark 
            ? const Color(0xFF1E1E1E) 
            : Colors.white,
        colorScheme: Theme.of(context).colorScheme.copyWith(
          background: theme.brightness == Brightness.dark 
              ? const Color(0xFF121212) 
              : Colors.white,
          surface: theme.brightness == Brightness.dark 
              ? const Color(0xFF1E1E1E) 
              : Colors.white,
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            _buildAnimatedBackground(),
            ...List.generate(20, (index) => _buildFloatingParticle(index)),
            SafeArea(
              child: Column(
                children: [
                  _buildSearchAndWeekSelector(theme, isDark),
                  Expanded(
                    child: _buildContentArea(theme, isDark),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContentArea(ThemeData theme, bool isDark) {
    if (_isLoading) {
      return Center(
        child: CircularProgressIndicator(
          valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF667eea)),
        ),
      );
    }

    final selectedDateOnly = DateTime(_selectedDay.year, _selectedDay.month, _selectedDay.day);
    List<Map<String, dynamic>> dayJobs = _jobsByDate[selectedDateOnly] ?? [];
    
    if (_searchQuery.isNotEmpty) {
      final query = _searchQuery.toLowerCase();
      dayJobs = dayJobs.where((job) {
        final jobName = (job['job_name'] as String? ?? '').toLowerCase();
        final youtubeUrl = (job['youtube_url'] as String? ?? '').toLowerCase();
        final status = (job['status'] as String? ?? '').toLowerCase();
        return jobName.contains(query) || youtubeUrl.contains(query) || status.contains(query);
      }).toList();
    }

    if (dayJobs.isEmpty) {
      if (_searchQuery.isNotEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.search_off_rounded,
                  size: 60,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 20),
              ShaderMask(
                shaderCallback: (Rect bounds) {
                  return const LinearGradient(
                    colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ).createShader(bounds);
                },
                child: const Text(
                  'No result',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    fontFamily: 'Ethnocentric',
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Search by job name or YouTube URL',
                style: TextStyle(
                  fontSize: 14,
                  color: theme.textTheme.bodySmall?.color?.withOpacity(0.7),
                ),
              ),
            ],
          ),
        );
      }

      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(30),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF667eea).withOpacity(0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const Icon(
                Icons.video_library_rounded,
                size: 70,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 24),
            ShaderMask(
              shaderCallback: (Rect bounds) {
                return const LinearGradient(
                  colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ).createShader(bounds);
              },
              child: const Text(
                'No Videos Today',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  fontFamily: 'Ethnocentric',
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: 280,
              child: Text(
                'No videos created on ${DateFormat('MMMM d, yyyy').format(_selectedDay)}',
                style: TextStyle(
                  fontSize: 14,
                  color: theme.textTheme.bodySmall?.color?.withOpacity(0.7),
                  height: 1.4,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      );
    }

    final endIndex = _currentPage * _jobsPerPage;
    final paginatedJobs = dayJobs.take(endIndex).toList();
    final showLoadMoreButton = endIndex < dayJobs.length;
    if (mounted) {
      setState(() {
        _hasMoreJobs = showLoadMoreButton;
      });
    }

    return RefreshIndicator(
      onRefresh: () async {
        await _loadJobs();
      },
      color: const Color(0xFF667eea),
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: paginatedJobs.length + (showLoadMoreButton ? 1 : 0),
        itemBuilder: (context, index) {
          if (showLoadMoreButton && index == paginatedJobs.length) {
            return _buildLoadMoreButton(theme);
          }
          final job = paginatedJobs[index];
          return _buildJobCard(theme, job);
        },
      ),
    );
  }

  Widget _buildJobCard(ThemeData theme, Map<String, dynamic> job) {
    final shortsData = job['shorts'];
    List<Map<String, dynamic>> shortsList = [];
    if (shortsData is Map<String, dynamic>) {
      shortsList = shortsData.values.cast<Map<String, dynamic>>().toList();
    } else if (shortsData is List) {
      shortsList = shortsData.cast<Map<String, dynamic>>();
    }
    final jobName = job['job_name'] as String? ?? 'Untitled Job';
    final status = job['status'] as String? ?? 'UNKNOWN';
    final createdDate = job['created_date'] as String? ?? '';
    final shortsCount = job['shorts_count'] as int? ?? 0;
    
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      elevation: 4,
      color: theme.brightness == Brightness.dark ? const Color(0xFF1E1E1E) : Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        jobName,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: theme.textTheme.bodyLarge?.color,
                          fontFamily: 'Ethnocentric',
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$shortsCount shorts generated',
                        style: TextStyle(
                          fontSize: 14,
                          color: theme.textTheme.bodyMedium?.color?.withOpacity(0.7),
                        ),
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: _getStatusColor(status).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _getStatusColor(status).withOpacity(0.3),
                          width: 1,
                        ),
                      ),
                      child: Text(
                        status,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _getStatusColor(status),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (shortsList.isNotEmpty) ...[
              SizedBox(
                height: 400,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: shortsList.length,
                  itemBuilder: (context, index) {
                    final short = shortsList[index] as Map<String, dynamic>;
                    return Container(
                      width: 300,
                      margin: const EdgeInsets.only(right: 12),
                      child: _buildShortCard(theme, short, job['job_id']),
                    );
                  },
                ),
              ),
            ] else ...[
              Container(
                height: 120,
                decoration: BoxDecoration(
                  color: theme.brightness == Brightness.dark 
                      ? const Color(0xFF2A2A2A) 
                      : const Color(0xFFF5F5F5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.video_library_outlined,
                        size: 40,
                        color: theme.textTheme.bodyMedium?.color?.withOpacity(0.5),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'No shorts available',
                        style: TextStyle(
                          fontSize: 14,
                          color: theme.textTheme.bodyMedium?.color?.withOpacity(0.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (createdDate.isNotEmpty) ...[
              Row(
                children: [
                  Icon(
                    Icons.access_time,
                    size: 14,
                    color: theme.textTheme.bodySmall?.color?.withOpacity(0.6),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Created: ${_formatDate(createdDate)}',
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.textTheme.bodySmall?.color?.withOpacity(0.6),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildShortCard(ThemeData theme, Map<String, dynamic> short, String jobId) {
    final shortId = '${jobId}_${short['id'] ?? short['key'] ?? ''}';
    final title = (short['title'] ?? 'Short').toString();
    final duration = _safeInt(short['duration']);
    final previewUrl = _safeString(short['preview_url']);
    final startTime = _safeDouble(short['start_time']);
    final endTime = _safeDouble(short['end_time']);
    
    // Se il previewUrl manca, prova a caricarlo direttamente da Firebase senza chiamate a servizi esterni
    if (previewUrl.isEmpty) {
      _ensureShortPreviewLoaded(jobId, short, shortId);
    }
    
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
                // Video preview
                Container(
                  height: 290,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    color: theme.brightness == Brightness.dark 
                        ? Color(0xFF2A2A2A) 
                        : Color(0xFFF5F5F5),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: previewUrl.isNotEmpty
                        ? _buildVideoPreview(shortId, previewUrl, theme)
                        : _buildPlaceholderPreview(theme),
                  ),
                ),
                
                const SizedBox(height: 12),
                
                // Short info
                Center(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      fontFamily: 'Ethnocentric',
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                
                const SizedBox(height: 6),
                
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.timer_outlined,
                      size: 14,
                      color: Colors.white.withOpacity(0.7),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _formatDurationFromSeconds(duration),
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withOpacity(0.7),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Icon(
                      Icons.play_circle_outline,
                      size: 14,
                      color: Colors.white.withOpacity(0.7),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${_formatTimeWithMinutes(startTime)} - ${_formatTimeWithMinutes(endTime)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withOpacity(0.7),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
  }

  Widget _buildVideoPreview(String shortId, String previewUrl, ThemeData theme) {
    if (!_videoInitialized.containsKey(shortId)) {
      // Inizializza il video player
      _initializeVideoPlayer(shortId, previewUrl);
    }
    
    if (_videoControllers.containsKey(shortId) && _videoInitialized[shortId] == true) {
      final controller = _videoControllers[shortId]!;
      
      // Verifica che il controller sia ancora valido
      if (!controller.value.isInitialized) {
        return _buildPlaceholderPreview(theme);
      }
      
      return Stack(
        fit: StackFit.expand,
        children: [
          // Video player con aspect ratio corretto e gestione frame verdi
          _buildVideoPlayer(controller),
          
          // Overlay con controlli
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withOpacity(0.3),
                    Colors.transparent,
                    Colors.transparent,
                    Colors.black.withOpacity(0.3),
                  ],
                ),
              ),
            ),
          ),
          
          // GestureDetector per tap su tutto il video
          Positioned.fill(
            child: GestureDetector(
              onTap: () {
                try {
                  if (controller.value.isPlaying) {
                    controller.pause();
                    setState(() {
                      _videoPlayingState[shortId] = false;
                      _showPauseIcon[shortId] = true;
                    });
                  } else {
                    controller.play();
                    setState(() {
                      _videoPlayingState[shortId] = true;
                      _showPauseIcon[shortId] = false;
                    });
                  }
                } catch (e) {
                  print('Error toggling video: $e');
                }
              },
              child: Container(
                color: Colors.transparent,
              ),
            ),
          ),
          
          // Pulsante play (solo quando in pausa e non si mostra l'icona di pausa)
          if (!controller.value.isPlaying && !(_showPauseIcon[shortId] ?? false))
            Center(
              child: GestureDetector(
                onTap: () {
                  try {
                    controller.play();
                    setState(() {
                      _videoPlayingState[shortId] = true;
                      _showPauseIcon[shortId] = false;
                    });
                  } catch (e) {
                    print('Error playing video: $e');
                  }
                },
                child: Icon(
                  Icons.play_arrow_rounded,
                  size: 40,
                  color: Colors.white.withOpacity(0.9),
                ),
              ),
            ),
          
          // Icona di pausa triangolare (solo quando in pausa e si deve mostrare)
          if (!controller.value.isPlaying && (_showPauseIcon[shortId] ?? false))
            Center(
              child: GestureDetector(
                onTap: () {
                  try {
                    controller.play();
                    setState(() {
                      _videoPlayingState[shortId] = true;
                      _showPauseIcon[shortId] = false;
                    });
                  } catch (e) {
                    print('Error playing video: $e');
                  }
                },
                child: Icon(
                  Icons.play_arrow_rounded,
                  size: 40,
                  color: Colors.white.withOpacity(0.9),
                ),
              ),
            ),
          
          // Progress bar e controlli tempo (come nel file esempio)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: EdgeInsets.only(top: 20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [
                    Colors.black.withOpacity(0.6),
                    Colors.black.withOpacity(0.2),
                    Colors.transparent,
                  ],
                  stops: [0.0, 0.5, 1.0],
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Progress bar
                  SliderTheme(
                    data: SliderThemeData(
                      thumbShape: RoundSliderThumbShape(enabledThumbRadius: 5),
                      trackHeight: 3,
                      trackShape: RoundedRectSliderTrackShape(),
                      activeTrackColor: Colors.white,
                      inactiveTrackColor: Colors.white.withOpacity(0.3),
                      thumbColor: Colors.white,
                      overlayColor: theme.colorScheme.primary.withOpacity(0.3),
                    ),
                    child: Slider(
                      value: controller.value.position.inSeconds.toDouble(),
                      min: 0.0,
                      max: controller.value.duration.inSeconds.toDouble() > 0 
                          ? controller.value.duration.inSeconds.toDouble() 
                          : 1.0,
                      onChanged: (value) {
                        try {
                          controller.seekTo(Duration(seconds: value.toInt()));
                          setState(() {});
                        } catch (e) {
                          print('Error seeking video: $e');
                        }
                      },
                    ),
                  ),
                  
                  // Time indicators - ora sotto la progress bar
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _formatDuration(controller.value.position),
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          _formatDuration(controller.value.duration),
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 2),
                ],
              ),
            ),
          ),
          
          // Indicatore di caricamento con scritta
          if (controller.value.isBuffering)
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.7),
                      shape: BoxShape.circle,
                    ),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Loading...',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
    } else {
      return _buildPlaceholderPreview(theme);
    }
  }

  // Metodo per costruire il video player con gestione frame verdi (come nel file esempio)
  Widget _buildVideoPlayer(VideoPlayerController controller) {
    try {
      // Verifica che il controller sia valido
      if (!controller.value.isInitialized) {
        return Container(
          color: Colors.black,
          child: Center(
            child: Text(
              'Video not available',
              style: TextStyle(color: Colors.white),
            ),
          ),
        );
      }
      
      // Check if the video is horizontal (aspect ratio > 1)
      final bool isHorizontalVideo = controller.value.aspectRatio > 1.0;
      
      if (isHorizontalVideo) {
        // For horizontal videos, show them full screen with FittedBox
        return Container(
          width: double.infinity,
          height: double.infinity,
          color: Colors.black, // Black background to avoid empty spaces
          child: FittedBox(
            fit: BoxFit.contain, // Scale to preserve aspect ratio
            child: SizedBox(
              width: controller.value.size.width,
              height: controller.value.size.height,
              child: VideoPlayer(controller),
            ),
          ),
        );
      } else {
        // For vertical videos, maintain the standard AspectRatio
        return Center(
          child: AspectRatio(
            aspectRatio: controller.value.aspectRatio,
            child: VideoPlayer(controller),
          ),
        );
      }
    } catch (e) {
      print('Error building video player: $e');
      return Container(
        color: Colors.black,
        child: Center(
          child: Text(
            'Video error',
            style: TextStyle(color: Colors.white),
          ),
        ),
      );
    }
  }

  Widget _buildPlaceholderPreview(ThemeData theme) {
    return Container(
      color: theme.brightness == Brightness.dark 
          ? const Color(0xFF2A2A2A) 
          : const Color(0xFFF5F5F5),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.video_library_outlined,
              size: 30,
              color: theme.textTheme.bodyMedium?.color?.withOpacity(0.5),
            ),
            const SizedBox(height: 4),
            Text(
              'Loading...',
              style: TextStyle(
                fontSize: 12,
                color: theme.textTheme.bodyMedium?.color?.withOpacity(0.5),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toUpperCase()) {
      case 'COMPLETED':
        return Colors.green;
      case 'PROCESSING':
        return Colors.orange;
      case 'RENDERING':
        return Colors.blue;
      case 'FAILED':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  String _formatDate(String dateString) {
    try {
      final date = DateTime.parse(dateString);
      return DateFormat('MMM d, yyyy').format(date);
    } catch (e) {
      return dateString;
    }
  }

  // Helper per formattare la durata (aggiornato per gestire Duration)
  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  // Helper per formattare la durata da secondi interi
  String _formatDurationFromSeconds(int seconds) {
    if (seconds < 60) {
      return '${seconds}s';
    } else {
      final minutes = seconds ~/ 60;
      final remainingSeconds = seconds % 60;
      return '${minutes}m ${remainingSeconds}s';
    }
  }

  // Helper per formattare il tempo in formato minuti.secondi (es: 75.5s -> 1.15m)
  String _formatTimeWithMinutes(double timeInSeconds) {
    if (timeInSeconds < 60) {
      return '${timeInSeconds.toStringAsFixed(1)}s';
    } else {
      final minutes = (timeInSeconds / 60).floor();
      final remainingSeconds = timeInSeconds % 60;
      final decimalMinutes = minutes + (remainingSeconds / 60);
      return '${decimalMinutes.toStringAsFixed(2)}m';
    }
  }

  // Helpers sicuri per cast di tipi potenzialmente dinamici
  String _safeString(dynamic value) {
    if (value == null) return '';
    return value.toString();
  }

  int _safeInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is double) return value.round();
    return int.tryParse(value.toString()) ?? 0;
  }

  double _safeDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    return double.tryParse(value.toString()) ?? 0.0;
  }

  // Carica da Firebase il preview_url dello short se mancante e inizializza il player
  Future<void> _ensureShortPreviewLoaded(String jobId, Map<String, dynamic> short, String shortId) async {
    try {
      final User? user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      // Determina la chiave dello short (indice nella lista o chiave della mappa)
      final dynamic rawKey = short['key'] ?? short['id'];
      if (rawKey == null) return;
      final String shortKey = rawKey.toString();

      final DatabaseReference ref = FirebaseDatabase.instance
          .ref()
          .child('users')
          .child(user.uid)
          .child('videos')
          .child(jobId)
          .child('shorts')
          .child(shortKey)
          .child('preview_url');

      final DataSnapshot snapshot = await ref.get();
      if (snapshot.exists && snapshot.value != null) {
        final String url = snapshot.value.toString();
        if (url.isNotEmpty) {
          setState(() {
            short['preview_url'] = url;
          });
          await _initializeVideoPlayer(shortId, url);
        }
      }
    } catch (e) {
      // Silenzia eventuali errori di rete/permessi per non disturbare l'UI
      // print('Error loading preview_url for $shortId: $e');
    }
  }

  Widget _buildLoadMoreButton(ThemeData theme) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: ElevatedButton(
          onPressed: _isLoadingMore ? null : _loadMoreJobs,
          style: ElevatedButton.styleFrom(
            backgroundColor: theme.colorScheme.primary.withOpacity(0.1),
            foregroundColor: theme.colorScheme.primary,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(25),
            ),
          ),
          child: _isLoadingMore
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'Loading...',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Icon(
                      Icons.expand_more,
                      size: 18,
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Load More Jobs',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildSearchAndWeekSelector(ThemeData theme, bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(25),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: Container(
                height: 42,
                decoration: BoxDecoration(
                  color: isDark 
                      ? Colors.white.withOpacity(0.15) 
                      : Colors.white.withOpacity(0.25),
                  borderRadius: BorderRadius.circular(25),
                  border: Border.all(
                    color: isDark 
                        ? Colors.white.withOpacity(0.2)
                        : Colors.white.withOpacity(0.4),
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: isDark 
                          ? Colors.black.withOpacity(0.4)
                          : Colors.black.withOpacity(0.15),
                      blurRadius: isDark ? 25 : 20,
                      spreadRadius: isDark ? 1 : 0,
                      offset: const Offset(0, 10),
                    ),
                    BoxShadow(
                      color: isDark 
                          ? Colors.white.withOpacity(0.1)
                          : Colors.white.withOpacity(0.6),
                      blurRadius: 2,
                      spreadRadius: -2,
                      offset: const Offset(0, 2),
                    ),
                  ],
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isDark 
                        ? [
                            Colors.white.withOpacity(0.2),
                            Colors.white.withOpacity(0.1),
                          ]
                        : [
                            Colors.white.withOpacity(0.3),
                            Colors.white.withOpacity(0.2),
                          ],
                  ),
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: (value) {
                    setState(() {
                      _searchQuery = value;
                      _currentPage = 1;
                      _hasMoreJobs = true;
                    });
                  },
                  decoration: InputDecoration(
                    hintText: 'Search videos by text...',
                    hintStyle: TextStyle(
                      color: theme.hintColor,
                      fontSize: 13,
                    ),
                    prefixIcon: Icon(
                      Icons.search,
                      color: theme.colorScheme.primary,
                      size: 18,
                    ),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 0,
                    ),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            iconSize: 16,
                            padding: EdgeInsets.zero,
                            icon: const Icon(Icons.clear, size: 16),
                            onPressed: () {
                              _searchController.clear();
                              setState(() {
                                _searchQuery = '';
                                _currentPage = 1;
                                _hasMoreJobs = true;
                              });
                            },
                            color: theme.hintColor,
                          )
                        : null,
                    isDense: true,
                    isCollapsed: false,
                    alignLabelWithHint: true,
                  ),
                  textAlignVertical: TextAlignVertical.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: theme.textTheme.bodyMedium?.color,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: Container(
                padding: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: isDark 
                      ? Colors.white.withOpacity(0.15) 
                      : Colors.white.withOpacity(0.25),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isDark 
                        ? Colors.white.withOpacity(0.2)
                        : Colors.white.withOpacity(0.4),
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: isDark 
                          ? Colors.black.withOpacity(0.4)
                          : Colors.black.withOpacity(0.15),
                      blurRadius: isDark ? 25 : 20,
                      spreadRadius: isDark ? 1 : 0,
                      offset: const Offset(0, 10),
                    ),
                    BoxShadow(
                      color: isDark 
                          ? Colors.white.withOpacity(0.1)
                          : Colors.white.withOpacity(0.6),
                      blurRadius: 2,
                      spreadRadius: -2,
                      offset: const Offset(0, 2),
                    ),
                  ],
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isDark 
                        ? [
                            Colors.white.withOpacity(0.2),
                            Colors.white.withOpacity(0.1),
                          ]
                        : [
                            Colors.white.withOpacity(0.3),
                            Colors.white.withOpacity(0.2),
                          ],
                  ),
                ),
                child: _isWeekSelectorVisible 
                    ? _buildExpandedWeekSelector(theme, isDark)
                    : _buildCollapsedWeekSelector(theme),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExpandedWeekSelector(ThemeData theme, bool isDark) {
    List<DateTime> weekDays = [];
    DateTime startOfWeek = _focusedDay.subtract(Duration(days: _focusedDay.weekday - 1));
    for (int i = 0; i < 7; i++) {
      weekDays.add(startOfWeek.add(Duration(days: i)));
    }
    Map<DateTime, int> videoCountsByDay = {};
    for (DateTime day in weekDays) {
      final dateOnly = DateTime(day.year, day.month, day.day);
      videoCountsByDay[dateOnly] = _jobsByDate[dateOnly]?.length ?? 0;
    }
    final today = DateTime.now();

    return AnimatedOpacity(
      opacity: 1.0,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeInOut,
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                iconSize: 16,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                icon: const Icon(Icons.chevron_left, size: 18),
                onPressed: () {
                  setState(() {
                    _focusedDay = _focusedDay.subtract(const Duration(days: 7));
                    final endOfDisplayedWeek = _focusedDay.add(const Duration(days: 6));
                    if (_selectedDay.isAfter(endOfDisplayedWeek) || 
                        _selectedDay.isBefore(_focusedDay) ||
                        _isDateInFuture(_selectedDay)) {
                      for (int i = 6; i >= 0; i--) {
                        final day = _focusedDay.add(Duration(days: i));
                        if (!_isDateInFuture(day)) {
                          _selectedDay = day;
                          break;
                        }
                      }
                    }
                  });
                  _loadJobsForSelectedDay();
                },
              ),
              InkWell(
                onTap: () {
                  _showMonthCalendarDialog(context, theme);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        const Color(0xFF667eea).withOpacity(0.1),
                        const Color(0xFF764ba2).withOpacity(0.1),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      ShaderMask(
                        shaderCallback: (Rect bounds) {
                          return const LinearGradient(
                            colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ).createShader(bounds);
                        },
                        child: Text(
                          DateFormat('MMM yyyy').format(_focusedDay),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      ShaderMask(
                        shaderCallback: (Rect bounds) {
                          return const LinearGradient(
                            colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ).createShader(bounds);
                        },
                        child: const Icon(
                          Icons.calendar_month_rounded,
                          size: 14,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                iconSize: 16,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                icon: Icon(
                  Icons.chevron_right, 
                  size: 18,
                  color: _weekContainsCurrentOrFutureDays(_focusedDay)
                      ? theme.disabledColor
                      : theme.iconTheme.color,
                ),
                onPressed: _weekContainsCurrentOrFutureDays(_focusedDay)
                    ? null 
                    : () {
                        setState(() {
                          _focusedDay = _focusedDay.add(const Duration(days: 7));
                          if (_selectedDay.isBefore(_focusedDay) || 
                              _selectedDay.isAfter(_focusedDay.add(const Duration(days: 6))) ||
                              _isDateInFuture(_selectedDay)) {
                            for (int i = 6; i >= 0; i--) {
                              final day = _focusedDay.add(Duration(days: i));
                              if (!_isDateInFuture(day)) {
                                _selectedDay = day;
                                break;
                              }
                            }
                          }
                        });
                        _loadJobsForSelectedDay();
                      },
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(
                  Icons.expand_less_rounded,
                  color: Color(0xFF667eea),
                  size: 20,
                ),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () {
                  setState(() {
                    _isWeekSelectorVisible = false;
                  });
                },
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List.generate(weekDays.length, (index) {
              final day = weekDays[index];
              final isSelected = isSameDay(day, _selectedDay);
              final isToday = isSameDay(day, today);
              final isFuture = _isDateInFuture(day);
              final dateOnly = DateTime(day.year, day.month, day.day);
              final videoCount = videoCountsByDay[dateOnly] ?? 0;
              String dayName = DateFormat('E').format(day).substring(0, 1);
              return GestureDetector(
                onTap: isFuture ? null : () {
                  setState(() {
                    _selectedDay = day;
                  });
                  _loadJobsForSelectedDay();
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 36,
                  height: 64,
                  decoration: BoxDecoration(
                    color: isSelected 
                        ? null
                        : isFuture
                            ? theme.disabledColor.withOpacity(0.1)
                            : theme.cardColor,
                    gradient: isSelected 
                        ? const LinearGradient(
                            colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          )
                        : null,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: isSelected && !isFuture
                        ? [
                            BoxShadow(
                              color: const Color(0xFF667eea).withOpacity(0.3),
                              blurRadius: 4,
                              offset: const Offset(0, 1),
                            ),
                          ]
                        : null,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      const SizedBox(height: 2),
                      Text(
                        dayName,
                        style: TextStyle(
                          fontSize: 9, 
                          fontWeight: FontWeight.w500,
                          color: isSelected 
                              ? Colors.white 
                              : isFuture
                                  ? theme.disabledColor
                                  : theme.textTheme.bodySmall?.color,
                        ),
                      ),
                      Text(
                        day.day.toString(),
                        style: TextStyle(
                          fontSize: 13, 
                          fontWeight: FontWeight.bold,
                          color: isSelected 
                              ? Colors.white 
                              : isFuture
                                  ? theme.disabledColor
                                  : isToday
                                      ? const Color(0xFF667eea)
                                      : theme.textTheme.bodyLarge?.color,
                        ),
                      ),
                      Container(
                        width: 14, 
                        height: 14,
                        decoration: videoCount > 0 && !isFuture
                          ? BoxDecoration(
                              color: isSelected 
                                  ? Colors.white.withOpacity(0.3) 
                                  : const Color(0xFF667eea).withOpacity(0.1),
                              shape: BoxShape.circle,
                            )
                          : null,
                        child: videoCount > 0 && !isFuture
                          ? Center(
                              child: Text(
                                videoCount.toString(),
                                style: TextStyle(
                                  fontSize: 8,
                                  fontWeight: FontWeight.bold,
                                  color: isSelected 
                                      ? Colors.white 
                                      : const Color(0xFF667eea),
                                ),
                              ),
                            )
                          : null,
                      ),
                      const SizedBox(height: 2),
                    ],
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildCollapsedWeekSelector(ThemeData theme) {
    return AnimatedOpacity(
      opacity: 1.0,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeInOut,
      child: Padding(
        padding: const EdgeInsets.only(top: 6, right: 16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text(
              'Published on ${DateFormat('d MMMM yyyy').format(_selectedDay)}',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: Color(0xFF667eea),
              ),
            ),
            const SizedBox(width: 16),
            IconButton(
              icon: const Icon(
                Icons.expand_more_rounded,
                color: Color(0xFF667eea),
                size: 20,
              ),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              onPressed: () {
                setState(() {
                  _isWeekSelectorVisible = true;
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showMonthCalendarDialog(BuildContext context, ThemeData theme) {
    showDialog(
      context: context,
      builder: (context) {
        return _PublishedMonthCalendarPage(
          focusedMonth: _focusedDay,
          jobsByDate: _jobsByDate,
        );
      },
    ).then((selectedDay) {
      if (selectedDay != null && selectedDay is DateTime) {
        setState(() {
          _selectedDay = selectedDay;
          _focusedDay = selectedDay;
        });
        _loadJobsForSelectedDay();
      }
    });
  }

  bool _isDateInFuture(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final compareDate = DateTime(date.year, date.month, date.day);
    return compareDate.isAfter(today);
  }

  bool _weekContainsCurrentOrFutureDays(DateTime weekStart) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final weekEnd = weekStart.add(const Duration(days: 6));
    return !weekEnd.isBefore(today);
  }

  Widget _buildAnimatedBackground() {
    return Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: Container(
            height: MediaQuery.of(context).size.height * 2,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.purple.withOpacity(0.15),
                  Colors.blue.withOpacity(0.08),
                  Colors.transparent,
                  Colors.purple.withOpacity(0.12),
                  Colors.blue.withOpacity(0.06),
                ],
                stops: const [0.0, 0.2, 0.5, 0.8, 1.0],
              ),
            ),
          ),
        ),
        ...List.generate(8, (index) => _buildGeometricShape(index)),
      ],
    );
  }

  Widget _buildGeometricShape(int index) {
    final random = math.Random(index);
    final size = random.nextDouble() * 100 + 50;
    final opacity = random.nextDouble() * 0.1 + 0.05;
    final color = index % 2 == 0 ? Colors.purple : Colors.blue;
    final speed = random.nextDouble() * 0.3 + 0.1;
    
    return Positioned(
      left: random.nextDouble() * MediaQuery.of(context).size.width,
      top: random.nextDouble() * MediaQuery.of(context).size.height * 2,
      child: AnimatedBuilder(
        animation: _fadeController,
        builder: (context, child) {
          return Transform.translate(
            offset: Offset(0, -_fadeController.value * speed * 100),
            child: Transform.rotate(
              angle: _fadeController.value * 0.002 * (index + 1),
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: color.withOpacity(opacity),
                  shape: index % 3 == 0 ? BoxShape.circle : BoxShape.rectangle,
                  borderRadius: index % 3 == 0 ? null : BorderRadius.circular(20),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFloatingParticle(int index) {
    final random = math.Random(index);
    final size = random.nextDouble() * 6 + 3;
    final speed = random.nextDouble() * 0.5 + 0.1;
    
    return Positioned(
      left: random.nextDouble() * MediaQuery.of(context).size.width,
      top: random.nextDouble() * MediaQuery.of(context).size.height * 2,
      child: AnimatedBuilder(
        animation: _fadeController,
        builder: (context, child) {
          return Transform.translate(
            offset: Offset(0, -_fadeController.value * speed * 100),
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: Colors.purple.withOpacity(0.4),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.purple.withOpacity(0.6),
                    blurRadius: 15,
                    spreadRadius: 3,
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// Helper function to check if two dates are the same day
bool isSameDay(DateTime a, DateTime b) {
  return a.year == b.year && a.month == b.month && a.day == b.day;
}

// Month calendar dialog (reused)
class _PublishedMonthCalendarPage extends StatefulWidget {
  final DateTime focusedMonth;
  final Map<DateTime, List<Map<String, dynamic>>> jobsByDate;

  const _PublishedMonthCalendarPage({
    Key? key,
    required this.focusedMonth,
    required this.jobsByDate,
  }) : super(key: key);

  @override
  State<_PublishedMonthCalendarPage> createState() => _PublishedMonthCalendarPageState();
}

class _PublishedMonthCalendarPageState extends State<_PublishedMonthCalendarPage> {
  late DateTime _focusedDay;
  late DateTime _selectedDay;

  @override
  void initState() {
    super.initState();
    _focusedDay = widget.focusedMonth;
    _selectedDay = widget.focusedMonth;
  }

  bool _isDateInFuture(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final compareDate = DateTime(date.year, date.month, date.day);
    return compareDate.isAfter(today);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final monthName = DateFormat('MMMM').format(_focusedDay);

    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      elevation: 8,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back_ios, size: 16),
                  onPressed: () {
                    setState(() {
                      _focusedDay = DateTime(
                        _focusedDay.year,
                        _focusedDay.month - 1,
                        1,
                      );
                    });
                  },
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        const Color(0xFF667eea).withOpacity(0.1),
                        const Color(0xFF764ba2).withOpacity(0.1),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF667eea).withOpacity(0.2),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: ShaderMask(
                    shaderCallback: (Rect bounds) {
                      return const LinearGradient(
                        colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ).createShader(bounds);
                    },
                    child: Text(
                      '$monthName ${_focusedDay.year}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.arrow_forward_ios, size: 16),
                  onPressed: () {
                    setState(() {
                      _focusedDay = DateTime(
                        _focusedDay.year,
                        _focusedDay.month + 1,
                        1,
                      );
                    });
                  },
                ),
              ],
            ),
            const SizedBox(height: 16),
            TableCalendar(
              firstDay: DateTime.utc(2020, 1, 1),
              lastDay: DateTime.utc(2030, 12, 31),
              focusedDay: _focusedDay,
              calendarFormat: CalendarFormat.month,
              eventLoader: (day) {
                final dateOnly = DateTime(day.year, day.month, day.day);
                final videoCount = widget.jobsByDate[dateOnly]?.length ?? 0;
                return videoCount > 0 ? List.generate(videoCount, (index) => 'video') : [];
              },
              selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
              headerStyle: const HeaderStyle(
                formatButtonVisible: false,
                titleCentered: true,
                titleTextStyle: TextStyle(
                  fontSize: 0,
                ),
                leftChevronVisible: false,
                rightChevronVisible: false,
                headerMargin: EdgeInsets.zero,
              ),
              daysOfWeekStyle: DaysOfWeekStyle(
                weekdayStyle: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: theme.textTheme.bodyLarge?.color,
                ),
                weekendStyle: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: theme.textTheme.bodyLarge?.color,
                ),
              ),
              calendarStyle: CalendarStyle(
                markersMaxCount: 1,
                markerDecoration: const BoxDecoration(
                  color: Colors.green,
                  shape: BoxShape.circle,
                ),
                todayDecoration: BoxDecoration(
                  color: theme.colorScheme.primary.withOpacity(0.3),
                  shape: BoxShape.circle,
                ),
                selectedDecoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  shape: BoxShape.circle,
                ),
                weekendTextStyle: TextStyle(
                  color: theme.colorScheme.primary.withOpacity(0.8),
                ),
                outsideTextStyle: TextStyle(
                  color: theme.colorScheme.onSurface.withOpacity(0.4),
                ),
                disabledTextStyle: const TextStyle(
                  color: Colors.grey,
                ),
                defaultDecoration: const BoxDecoration(shape: BoxShape.circle),
                cellMargin: const EdgeInsets.all(4),
              ),
              enabledDayPredicate: (day) => !_isDateInFuture(day),
              onDaySelected: (selectedDay, focusedDay) {
                if (!_isDateInFuture(selectedDay)) {
                  setState(() {
                    _selectedDay = selectedDay;
                    _focusedDay = focusedDay;
                  });
                  Navigator.of(context).pop(_selectedDay);
                }
              },
              onPageChanged: (focusedDay) {
                setState(() {
                  _focusedDay = focusedDay;
                });
              },
              pageAnimationEnabled: true,
              pageAnimationCurve: Curves.easeInOut,
              pageAnimationDuration: const Duration(milliseconds: 300),
            ),
          ],
        ),
      ),
    );
  }


}
