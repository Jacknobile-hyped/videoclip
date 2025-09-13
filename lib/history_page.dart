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

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> with TickerProviderStateMixin, WidgetsBindingObserver {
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
  
  
  // Pagination variables
  int _currentPage = 1;
  static const int _jobsPerPage = 3;
  bool _hasMoreJobs = true;
  bool _isLoadingMore = false;
  
  // Video carousel variables
  final PageController _videoPageController = PageController(viewportFraction: 0.85);
  int _currentVideoPage = 0;
  
  // Video play state management
  Map<String, bool> _videoPlayingState = {};
  Map<String, bool> _showPauseIcon = {};
  
  // Inizializzazione video in modo sequenziale
  List<MapEntry<String, String>> _videoInitQueue = [];
  bool _isVideoInitInProgress = false;
  Set<String> _queuedOrInitializing = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeAnimations();
    _loadJobs();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.paused || state == AppLifecycleState.detached) {
      // Ferma tutti i video quando l'app va in background o viene chiusa
      _stopAllVideos();
    }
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

  // Carica i job dall'utente direttamente dal Firebase Database
  Future<void> _loadJobs() async {
    try {
      setState(() {
        _isLoading = true;
        _currentPage = 1;
        _hasMoreJobs = true;
      });
      
      final User? user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        setState(() {
          _isLoading = false;
        });
        return;
      }

      // Leggi direttamente dal Firebase Database
      final DatabaseReference ref = FirebaseDatabase.instance
          .ref()
          .child('users')
          .child(user.uid)
          .child('videos');

      final DataSnapshot snapshot = await ref.get();
      
      if (!snapshot.exists) {
        setState(() {
          _jobs = [];
          _jobsByDate = {};
          _isLoading = false;
        });
        return;
      }

      final Map<dynamic, dynamic>? data = snapshot.value as Map<dynamic, dynamic>?;
      if (data == null) {
        setState(() {
          _jobs = [];
          _jobsByDate = {};
          _isLoading = false;
        });
        return;
      }

      // Converte i dati in una lista di job
      final List<Map<String, dynamic>> allJobs = [];
      
      data.forEach((jobId, jobData) {
        if (jobData is Map) {
          final job = Map<String, dynamic>.from(jobData);
          job['job_id'] = jobId;
          
          // Leggi lo status direttamente dal database
          final status = job['status'] as String? ?? 'UNKNOWN';
          job['status'] = status;
          
          allJobs.add(job);
        }
      });
      
      // Raggruppa i job per data
      final Map<DateTime, List<Map<String, dynamic>>> jobsByDate = {};
      
      for (final job in allJobs) {
        final createdDate = job['created_date'] as String? ?? '';
        if (createdDate.isNotEmpty) {
          try {
            final date = DateTime.parse(createdDate);
            final dateOnly = DateTime(date.year, date.month, date.day);
            
            if (jobsByDate[dateOnly] == null) {
              jobsByDate[dateOnly] = [];
            }
            jobsByDate[dateOnly]!.add(job);
          } catch (e) {
            print('Error parsing date $createdDate: $e');
          }
        }
      }
      
      setState(() {
        _jobs = allJobs;
        _jobsByDate = jobsByDate;
        _isLoading = false;
      });
      
    } catch (e) {
      print('Error loading jobs: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  // Ricarica i job per il giorno selezionato (per aggiornare i conteggi)
  Future<void> _loadJobsForSelectedDay() async {
    // I dati sono già caricati, questo metodo serve solo per aggiornare l'UI
    setState(() {
      // Reset pagination when changing days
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
      // Simula un breve delay per mostrare l'animazione di caricamento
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


  // Aggiorna _jobsByDate dopo le modifiche
  void _updateJobsByDate() {
    final Map<DateTime, List<Map<String, dynamic>>> jobsByDate = {};
    
    for (final job in _jobs) {
      final createdDate = job['created_date'] as String? ?? '';
      if (createdDate.isNotEmpty) {
        try {
          final date = DateTime.parse(createdDate);
          final dateOnly = DateTime(date.year, date.month, date.day);
          
          if (jobsByDate[dateOnly] == null) {
            jobsByDate[dateOnly] = [];
          }
          jobsByDate[dateOnly]!.add(job);
        } catch (e) {
          print('Error parsing date $createdDate: $e');
        }
      }
    }
    
    _jobsByDate = jobsByDate;
  }

  // Calcola la durata di un short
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
    if (_queuedOrInitializing.contains(shortId)) return;

    _queuedOrInitializing.add(shortId);
    _videoInitQueue.add(MapEntry(shortId, previewUrl));
    _processNextVideoInit();
  }

  Future<void> _processNextVideoInit() async {
    if (_isVideoInitInProgress) return;
    if (_videoInitQueue.isEmpty) return;

    _isVideoInitInProgress = true;
    final MapEntry<String, String> item = _videoInitQueue.removeAt(0);
    final String shortId = item.key;
    final String previewUrl = item.value;

    try {
      if (_videoControllers.containsKey(shortId) || previewUrl.isEmpty) return;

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
    } finally {
      _isVideoInitInProgress = false;
      _queuedOrInitializing.remove(shortId);
      if (_videoInitQueue.isNotEmpty) {
        _processNextVideoInit();
      }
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



  // Ottieni il job corrente basato sulla pagina
  Map<String, dynamic>? _getCurrentJob() {
    // Ottieni i job per il giorno selezionato
    final selectedDateOnly = DateTime(_selectedDay.year, _selectedDay.month, _selectedDay.day);
    List<Map<String, dynamic>> dayJobs = _jobsByDate[selectedDateOnly] ?? [];
    
    // Filtra i job in base alla ricerca
    if (_searchQuery.isNotEmpty) {
      final query = _searchQuery.toLowerCase();
      dayJobs = dayJobs.where((job) {
        final jobName = (job['job_name'] as String? ?? '').toLowerCase();
        final youtubeUrl = (job['youtube_url'] as String? ?? '').toLowerCase();
        final status = (job['status'] as String? ?? '').toLowerCase();
        return jobName.contains(query) ||
               youtubeUrl.contains(query) || 
               status.contains(query);
      }).toList();
    }
    
    // Applica la paginazione
    final startIndex = 0;
    final endIndex = _currentPage * _jobsPerPage;
    final paginatedJobs = dayJobs.take(endIndex).toList();
    
    // Per ora restituiamo il primo job, ma potresti voler gestire più job
    return paginatedJobs.isNotEmpty ? paginatedJobs.first : null;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchController.dispose();
    _fadeController.dispose();
    _slideController.dispose();
    _videoPageController.dispose();
    
    // Ferma tutti i video prima di disporli
    _stopAllVideos();
    
    // Dispose video controllers
    for (var controller in _videoControllers.values) {
      controller.dispose();
    }
    _videoControllers.clear();
    _videoPlayingState.clear();
    _showPauseIcon.clear();
    
    super.dispose();
  }

  // Ferma tutti i video in riproduzione
  void _stopAllVideos() {
    for (var entry in _videoControllers.entries) {
      if (entry.value.value.isPlaying) {
        entry.value.pause();
      }
    }
    if (mounted) {
      setState(() {
        _videoPlayingState.clear();
        _showPauseIcon.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    
    return Theme(
      data: Theme.of(context).copyWith(
        brightness: theme.brightness,
        scaffoldBackgroundColor: theme.brightness == Brightness.dark 
            ? Color(0xFF121212) 
            : Colors.white,
        cardColor: theme.brightness == Brightness.dark 
            ? Color(0xFF1E1E1E) 
            : Colors.white,
        colorScheme: Theme.of(context).colorScheme.copyWith(
          background: theme.brightness == Brightness.dark 
              ? Color(0xFF121212) 
              : Colors.white,
          surface: theme.brightness == Brightness.dark 
              ? Color(0xFF1E1E1E) 
              : Colors.white,
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            // Animated Background
            _buildAnimatedBackground(),
            
            // Floating Particles
            ...List.generate(20, (index) => _buildFloatingParticle(index)),
            
            // Main content area
            SafeArea(
              child: Column(
                children: [
                  const SizedBox(height: 20),
                  // Search bar and week selector
                  _buildSearchAndWeekSelector(theme, isDark),
                  
                  // Content area with search functionality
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
          valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF667eea)),
        ),
      );
    }

    // Ottieni i job per il giorno selezionato
    final selectedDateOnly = DateTime(_selectedDay.year, _selectedDay.month, _selectedDay.day);
    List<Map<String, dynamic>> dayJobs = _jobsByDate[selectedDateOnly] ?? [];
    
    // Filtra i job in base alla ricerca
    if (_searchQuery.isNotEmpty) {
      final query = _searchQuery.toLowerCase();
      dayJobs = dayJobs.where((job) {
        final jobName = (job['job_name'] as String? ?? '').toLowerCase();
        final youtubeUrl = (job['youtube_url'] as String? ?? '').toLowerCase();
        final status = (job['status'] as String? ?? '').toLowerCase();
        return jobName.contains(query) ||
               youtubeUrl.contains(query) || 
               status.contains(query);
      }).toList();
    }

    // Se non ci sono risultati dalla ricerca
    if (dayJobs.isEmpty) {
      if (_searchQuery.isNotEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Color(0xFF667eea),
                      Color(0xFF764ba2),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    transform: GradientRotation(135 * 3.14159 / 180),
                  ),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.search_off_rounded,
                  size: 60,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 20),
              ShaderMask(
                shaderCallback: (Rect bounds) {
                  return LinearGradient(
                    colors: [
                      Color(0xFF667eea),
                      Color(0xFF764ba2),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    transform: GradientRotation(135 * 3.14159 / 180),
                  ).createShader(bounds);
                },
                child: Text(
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
      
      // Se non c'è ricerca ma non ci sono job per questo giorno
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(30),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color(0xFF667eea),
                    Color(0xFF764ba2),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  transform: GradientRotation(135 * 3.14159 / 180),
                ),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Color(0xFF667eea).withOpacity(0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Icon(
                Icons.video_library_rounded,
                size: 70,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 24),
            ShaderMask(
              shaderCallback: (Rect bounds) {
                return LinearGradient(
                  colors: [
                    Color(0xFF667eea),
                    Color(0xFF764ba2),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  transform: GradientRotation(135 * 3.14159 / 180),
                ).createShader(bounds);
              },
              child: Text(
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

    // Applica la paginazione
    final startIndex = 0;
    final endIndex = _currentPage * _jobsPerPage;
    final paginatedJobs = dayJobs.take(endIndex).toList();
    final showLoadMoreButton = endIndex < dayJobs.length;
    
    // Aggiorna lo stato per il bottone "Load More"
    if (mounted) {
      setState(() {
        _hasMoreJobs = showLoadMoreButton;
      });
    }

    // Se ci sono risultati, mostra la lista dei job per il giorno selezionato
    return RefreshIndicator(
      onRefresh: () async {
        await _loadJobs();
      },
      color: Color(0xFF667eea),
      child: ListView.builder(
      padding: const EdgeInsets.all(16),
        itemCount: paginatedJobs.length + (showLoadMoreButton ? 1 : 0),
      itemBuilder: (context, index) {
          // Se è l'ultimo elemento e c'è il bottone "Load More"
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
    // Gestisci sia il caso in cui shorts è una Map che una List
    final shortsData = job['shorts'];
    final List<Map<String, dynamic>> shortsList = _extractShorts(shortsData);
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
      color: theme.brightness == Brightness.dark ? Color(0xFF1E1E1E) : Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header del job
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
                        '${shortsCount} shorts generated',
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
            
            // Shorts carousel (one video at a time)
            if (shortsList.isNotEmpty) ...[
              SizedBox(
                height: 390,
                child: PageView.builder(
                  controller: _videoPageController,
                  onPageChanged: (index) {
                    setState(() {
                      _currentVideoPage = index;
                    });
                  },
                  padEnds: true,
                  itemCount: shortsList.length,
                  itemBuilder: (context, index) {
                    final short = shortsList[index];
                    return Container(
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      child: _buildShortCard(theme, short, job['job_id']),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
              // Video page indicators
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  shortsList.length,
                  (index) => AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    width: _currentVideoPage == index ? 24 : 8,
                    height: 8,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(4),
                      color: _currentVideoPage == index
                          ? Color(0xFF667eea)
                          : Colors.white.withOpacity(0.4),
                    ),
                  ),
                ),
              ),
            ] else ...[
              Container(
                height: 120,
                decoration: BoxDecoration(
                  color: theme.brightness == Brightness.dark 
                      ? Color(0xFF2A2A2A) 
                      : Color(0xFFF5F5F5),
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
            
            // Footer con data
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

  // Widget per la card di un singolo short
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

  // Normalizza e converte dinamiche varianti di mappa/lista shorts in List<Map<String, dynamic>>
  List<Map<String, dynamic>> _extractShorts(dynamic shortsData) {
    final List<Map<String, dynamic>> result = [];

    if (shortsData is Map) {
      shortsData.forEach((key, value) {
        if (value is Map) {
          // Converte Map<dynamic, dynamic> in Map<String, dynamic>
          final normalized = value.map((k, v) => MapEntry(k.toString(), v));
          // Allego la chiave originale come 'key' per riferimenti futuri
          normalized['key'] = key.toString();
          result.add(normalized);
        }
      });
    } else if (shortsData is List) {
      for (int i = 0; i < shortsData.length; i++) {
        final value = shortsData[i];
        if (value is Map) {
          final normalized = value.map((k, v) => MapEntry(k.toString(), v));
          // Allego l'indice come key se manca
          normalized['key'] = (normalized['key'] ?? i).toString();
          result.add(normalized);
        }
      }
    }

    return result;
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

  // Widget per il preview del video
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

  // Widget placeholder quando non c'è video
  Widget _buildPlaceholderPreview(ThemeData theme) {
    return Container(
      color: theme.brightness == Brightness.dark 
          ? Color(0xFF2A2A2A) 
          : Color(0xFFF5F5F5),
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

  // Helper per ottenere il colore dello status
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

  // Helper per formattare la data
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


  // Widget per il bottone Load More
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
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(theme.colorScheme.primary),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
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
                  children: [
                    Icon(
                      Icons.expand_more,
                      size: 18,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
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
          // Search bar with glass effect
          ClipRRect(
            borderRadius: BorderRadius.circular(25),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: Container(
                height: 42,
                decoration: BoxDecoration(
                  // Effetto vetro sospeso
                  color: isDark 
                      ? Colors.white.withOpacity(0.15) 
                      : Colors.white.withOpacity(0.25),
                  borderRadius: BorderRadius.circular(25),
                  // Bordo con effetto vetro
                  border: Border.all(
                    color: isDark 
                        ? Colors.white.withOpacity(0.2)
                        : Colors.white.withOpacity(0.4),
                    width: 1,
                  ),
                  // Ombre per effetto sospeso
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
                  // Gradiente sottile per effetto vetro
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
                      // Reset pagination when searching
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
                              // Reset pagination when clearing search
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
          
          // Week selector with glass effect
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: Container(
                padding: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  // Effetto vetro sospeso
                  color: isDark 
                      ? Colors.white.withOpacity(0.15) 
                      : Colors.white.withOpacity(0.25),
                  borderRadius: BorderRadius.circular(20),
                  // Bordo con effetto vetro
                  border: Border.all(
                    color: isDark 
                        ? Colors.white.withOpacity(0.2)
                        : Colors.white.withOpacity(0.4),
                    width: 1,
                  ),
                  // Ombre per effetto sospeso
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
                  // Gradiente sottile per effetto vetro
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

  // Widget per il selettore settimanale espanso
  Widget _buildExpandedWeekSelector(ThemeData theme, bool isDark) {
    // Generate week days starting from Monday of current week
    List<DateTime> weekDays = [];
    DateTime startOfWeek = _focusedDay.subtract(Duration(days: _focusedDay.weekday - 1));
    for (int i = 0; i < 7; i++) {
      weekDays.add(startOfWeek.add(Duration(days: i)));
    }
    
    // Calculate video counts for each day of the week
    Map<DateTime, int> videoCountsByDay = {};
    for (DateTime day in weekDays) {
      final dateOnly = DateTime(day.year, day.month, day.day);
      videoCountsByDay[dateOnly] = _jobsByDate[dateOnly]?.length ?? 0;
    }
    
    // Get today's date for navigation restriction
    final today = DateTime.now();
    
    return AnimatedOpacity(
      opacity: 1.0,
      duration: Duration(milliseconds: 250),
      curve: Curves.easeInOut,
      child: Column(
        children: [
          // Header row con mese e pulsanti
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Left arrow
              IconButton(
                iconSize: 16,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                icon: Icon(Icons.chevron_left, size: 18),
                onPressed: () {
                  setState(() {
                    _focusedDay = _focusedDay.subtract(const Duration(days: 7));
                    // If the selected day is no longer visible or is in the future, adjust it
                    final endOfDisplayedWeek = _focusedDay.add(Duration(days: 6));
                    if (_selectedDay.isAfter(endOfDisplayedWeek) || 
                        _selectedDay.isBefore(_focusedDay) ||
                        _isDateInFuture(_selectedDay)) {
                      // Find the most recent non-future day in the visible week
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
            
              // Month indicator - clickable with integrated calendar icon
              InkWell(
                onTap: () {
                  // Open the full month calendar view
                  _showMonthCalendarDialog(context, theme);
                },
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Color(0xFF667eea).withOpacity(0.1),
                        Color(0xFF764ba2).withOpacity(0.1),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      transform: GradientRotation(135 * 3.14159 / 180),
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      ShaderMask(
                        shaderCallback: (Rect bounds) {
                          return LinearGradient(
                            colors: [
                              Color(0xFF667eea),
                              Color(0xFF764ba2),
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            transform: GradientRotation(135 * 3.14159 / 180),
                          ).createShader(bounds);
                        },
                        child: Text(
                          DateFormat('MMM yyyy').format(_focusedDay),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      SizedBox(width: 4),
                      ShaderMask(
                        shaderCallback: (Rect bounds) {
                          return LinearGradient(
                            colors: [
                              Color(0xFF667eea),
                              Color(0xFF764ba2),
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            transform: GradientRotation(135 * 3.14159 / 180),
                          ).createShader(bounds);
                        },
                        child: Icon(
                          Icons.calendar_month_rounded,
                          size: 14,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              
              // Right arrow
              IconButton(
                iconSize: 16,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                icon: Icon(
                  Icons.chevron_right, 
                  size: 18,
                  // Gray out the icon if we're already showing the current week
                  color: _weekContainsCurrentOrFutureDays(_focusedDay)
                      ? theme.disabledColor
                      : theme.iconTheme.color,
                ),
                onPressed: _weekContainsCurrentOrFutureDays(_focusedDay)
                    ? null // Disable if we're showing a week that includes today
                    : () {
                        setState(() {
                          _focusedDay = _focusedDay.add(const Duration(days: 7));
                          // If the selected day is no longer visible or is in the future, adjust it
                          if (_selectedDay.isBefore(_focusedDay) || 
                              _selectedDay.isAfter(_focusedDay.add(Duration(days: 6))) ||
                              _isDateInFuture(_selectedDay)) {
                            // Find the most recent non-future day in the visible week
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
              
              // Spaziatore
              Spacer(),
              
              // Pulsante per collassare
              IconButton(
                icon: Icon(
                  Icons.expand_less_rounded,
                  color: Color(0xFF667eea),
                  size: 20,
                ),
                padding: EdgeInsets.zero,
                constraints: BoxConstraints(),
                onPressed: () {
                  setState(() {
                    _isWeekSelectorVisible = false;
                  });
                },
              ),
            ],
          ),
          
          const SizedBox(height: 4),
          
          // Week day selector
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List.generate(weekDays.length, (index) {
              final day = weekDays[index];
              final isSelected = isSameDay(day, _selectedDay);
              final isToday = isSameDay(day, today);
              final isFuture = _isDateInFuture(day);
              final dateOnly = DateTime(day.year, day.month, day.day);
              final videoCount = videoCountsByDay[dateOnly] ?? 0;
              
              // Day names (M, T, W, etc.) - even shorter
              String dayName = DateFormat('E').format(day).substring(0, 1);
              
              return GestureDetector(
                onTap: isFuture ? null : () {
                  setState(() {
                    _selectedDay = day;
                  });
                  // Ricarica i video per il giorno selezionato
                  _loadJobsForSelectedDay();
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 36, // Slightly wider
                  height: 64, // Much taller to avoid overflow
                  decoration: BoxDecoration(
                    color: isSelected 
                        ? null
                        : isFuture
                            ? theme.disabledColor.withOpacity(0.1)
                            : theme.cardColor,
                    gradient: isSelected 
                        ? LinearGradient(
                            colors: [
                              Color(0xFF667eea),
                              Color(0xFF764ba2),
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            transform: GradientRotation(135 * 3.14159 / 180),
                          )
                        : null,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: isSelected && !isFuture
                        ? [
                            BoxShadow(
                              color: Color(0xFF667eea).withOpacity(0.3),
                              blurRadius: 4,
                              offset: const Offset(0, 1),
                            ),
                          ]
                        : null,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      SizedBox(height: 2), // Add top spacer
                      // Day letter (M, T, W...)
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
                      
                      // Day number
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
                                      ? Color(0xFF667eea)
                                      : theme.textTheme.bodyLarge?.color,
                        ),
                      ),
                      
                      // Video count indicator or placeholder
                      Container(
                        width: 14, 
                        height: 14,
                        decoration: videoCount > 0 && !isFuture
                          ? BoxDecoration(
                              color: isSelected 
                                  ? Colors.white.withOpacity(0.3) 
                                  : Color(0xFF667eea).withOpacity(0.1),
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
                                      : Color(0xFF667eea),
                                ),
                              ),
                            )
                          : null,
                      ),
                      SizedBox(height: 2), // Add bottom spacer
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
  
  // Widget per il selettore compatto (quando è chiuso)
  Widget _buildCollapsedWeekSelector(ThemeData theme) {
    return AnimatedOpacity(
      opacity: 1.0,
      duration: Duration(milliseconds: 250),
      curve: Curves.easeInOut,
      child: Padding(
        padding: const EdgeInsets.only(top: 6, right: 16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Data attualmente selezionata
            Text(
              'Published on ${DateFormat('d MMMM yyyy').format(_selectedDay)}',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: Color(0xFF667eea),
              ),
            ),
            
            const SizedBox(width: 16),
            
            // Pulsante per espandere
            IconButton(
              icon: Icon(
                Icons.expand_more_rounded,
                color: Color(0xFF667eea),
                size: 20,
              ),
              padding: EdgeInsets.zero,
              constraints: BoxConstraints(),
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
      // Se l'utente ha selezionato un giorno, aggiorniamo la vista settimanale
      if (selectedDay != null && selectedDay is DateTime) {
        setState(() {
          _selectedDay = selectedDay;
          _focusedDay = selectedDay;
        });
        _loadJobsForSelectedDay();
      }
    });
  }
  
  // Check if a date is in the future
  bool _isDateInFuture(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final compareDate = DateTime(date.year, date.month, date.day);
    // Consider only strictly future days as "future"
    return compareDate.isAfter(today);
  }
  
  // Check if a week contains today or future dates
  bool _weekContainsCurrentOrFutureDays(DateTime weekStart) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final weekEnd = weekStart.add(Duration(days: 6));
    
    // If the end of the week is on or after today, the week contains today or future days
    return !weekEnd.isBefore(today);
  }

  Widget _buildAnimatedBackground() {
    return Stack(
      children: [
        // Base gradient layer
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
        
        // Animated geometric shapes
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

// Month calendar dialog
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

  // Check if a date is in the future
  bool _isDateInFuture(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final compareDate = DateTime(date.year, date.month, date.day);
    // Consider only strictly future days as "future"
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
            // Header with month name and navigation
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: Icon(Icons.arrow_back_ios, size: 16),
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
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Color(0xFF667eea).withOpacity(0.1),
                        Color(0xFF764ba2).withOpacity(0.1),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      transform: GradientRotation(135 * 3.14159 / 180),
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Color(0xFF667eea).withOpacity(0.2),
                        blurRadius: 4,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: ShaderMask(
                    shaderCallback: (Rect bounds) {
                      return LinearGradient(
                        colors: [
                          Color(0xFF667eea),
                          Color(0xFF764ba2),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        transform: GradientRotation(135 * 3.14159 / 180),
                      ).createShader(bounds);
                    },
                    child: Text(
                      '$monthName ${_focusedDay.year}',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.arrow_forward_ios, size: 16),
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
            
            // Calendar
            TableCalendar(
              firstDay: DateTime.utc(2020, 1, 1),
              lastDay: DateTime.utc(2030, 12, 31),
              focusedDay: _focusedDay,
              calendarFormat: CalendarFormat.month,
              eventLoader: (day) {
                // Mostra eventi per i giorni che hanno video
                final dateOnly = DateTime(day.year, day.month, day.day);
                final videoCount = widget.jobsByDate[dateOnly]?.length ?? 0;
                return videoCount > 0 ? List.generate(videoCount, (index) => 'video') : [];
              },
              selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
              headerStyle: HeaderStyle(
                formatButtonVisible: false,
                titleCentered: true,
                titleTextStyle: TextStyle(
                  fontSize: 0, // Hide the default title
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
                markerDecoration: BoxDecoration(
                  color: Colors.green, // Green dot for videos
                  shape: BoxShape.circle,
                ),
                todayDecoration: BoxDecoration(
                  color: theme.colorScheme.primary.withOpacity(0.3),
                  shape: BoxShape.circle,
                ),
                selectedDecoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Color(0xFF667eea),
                      Color(0xFF764ba2),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    transform: GradientRotation(135 * 3.14159 / 180),
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Color(0xFF667eea).withOpacity(0.3),
                      blurRadius: 4,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                weekendTextStyle: TextStyle(
                  color: theme.colorScheme.primary.withOpacity(0.8),
                ),
                outsideTextStyle: TextStyle(
                  color: theme.colorScheme.onSurface.withOpacity(0.4),
                ),
                // Style for disabled days (future only)
                disabledTextStyle: TextStyle(
                  color: Colors.grey.withOpacity(0.3),
                ),
                defaultDecoration: const BoxDecoration(shape: BoxShape.circle),
                cellMargin: const EdgeInsets.all(4),
              ),
              // Disable only future days, allow past days
              enabledDayPredicate: (day) => !_isDateInFuture(day),
              onDaySelected: (selectedDay, focusedDay) {
                // Permetti la selezione di tutti i giorni che non sono nel futuro
                if (!_isDateInFuture(selectedDay)) {
                  setState(() {
                    _selectedDay = selectedDay;
                    _focusedDay = focusedDay;
                  });
                  
                  // Close the dialog and return the selected day
                  Navigator.of(context).pop(_selectedDay);
                }
              },
              onPageChanged: (focusedDay) {
                setState(() {
                  _focusedDay = focusedDay;
                });
              },
              // Aggiungo animazioni di pagina più fluide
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