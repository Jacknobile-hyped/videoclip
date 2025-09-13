import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_auth/firebase_auth.dart';

class FirebaseJobService {
  static final DatabaseReference _database = FirebaseDatabase.instance.ref();
  static final User? _currentUser = FirebaseAuth.instance.currentUser;

  /// Salva le informazioni complete del job Swiftia in Firebase
  /// Path: users/{uid}/videos/{jobId}
  static Future<void> saveSwiftiaJob({
    required String jobId,
    required String youtubeVideoId,
    required String youtubeUrl,
    required String jobName,
    required String status,
    required List<Map<String, dynamic>> shorts,
    String? preset,
    Map<String, dynamic>? renderOptions,
    String? renderId,
    String? renderStatus,
    String? renderUrl,
    int? renderSize,
    Map<String, dynamic>? error,
  }) async {
    try {
      if (_currentUser == null) {
        print('[FirebaseJobService] No authenticated user');
        return;
      }

      final String userId = _currentUser!.uid;
      final DateTime now = DateTime.now();

      // Path principale: users/{uid}/videos/{jobId}
      final DatabaseReference jobRef = _database
          .child('users')
          .child(userId)
          .child('videos')
          .child(jobId);

      // Dati principali del job
      final Map<String, dynamic> jobData = {
        'job_id': jobId,
        'youtube_video_id': youtubeVideoId,
        'youtube_url': youtubeUrl,
        'job_name': jobName,
        'status': status,
        'created_at': ServerValue.timestamp,
        'created_date': now.toIso8601String(),
        'updated_at': ServerValue.timestamp,
        'updated_date': now.toIso8601String(),
        'shorts_count': shorts.length,
        'preset': preset ?? 'DEFAULT',
        'service': 'swiftia_ai',
      };

      // Aggiungi opzioni di rendering se presenti
      if (renderOptions != null) {
        jobData['render_options'] = renderOptions;
      }

      // Aggiungi informazioni di rendering se presenti
      if (renderId != null) {
        jobData['render_id'] = renderId;
        jobData['render_status'] = renderStatus ?? 'pending';
        if (renderUrl != null) {
          jobData['render_url'] = renderUrl;
        }
        if (renderSize != null) {
          jobData['render_size'] = renderSize;
        }
      }

      // Aggiungi errori se presenti
      if (error != null) {
        jobData['error'] = error;
      }

      // Salva i dati principali del job
      await jobRef.set(jobData);

      // Salva i dettagli dei shorts in una sottocartella
      if (shorts.isNotEmpty) {
        final DatabaseReference shortsRef = jobRef.child('shorts');
        
        for (int i = 0; i < shorts.length; i++) {
          final Map<String, dynamic> shortData = {
            'id': shorts[i]['id'] ?? i,
            'title': shorts[i]['title'] ?? 'Short ${i + 1}',
            'start_time': shorts[i]['startTime'] ?? shorts[i]['start'],
            'end_time': shorts[i]['endTime'] ?? shorts[i]['end'],
            'duration': _calculateDuration(
              shorts[i]['startTime'] ?? shorts[i]['start'],
              shorts[i]['endTime'] ?? shorts[i]['end'],
            ),
            'description': shorts[i]['description'] ?? '',
            'transcript': shorts[i]['transcript'] ?? shorts[i]['text'] ?? '',
            'preview_url': shorts[i]['cropFileUrl'] ?? '', // URL del video ritagliato
            'reason': shorts[i]['reason'] ?? '', // Motivo della selezione (solo per AI-generated)
            'start_id': shorts[i]['startId'], // Indice di inizio nella trascrizione
            'end_id': shorts[i]['endId'], // Indice di fine nella trascrizione
            'created_at': ServerValue.timestamp,
            'created_date': now.toIso8601String(),
          };

          await shortsRef.child(i.toString()).set(shortData);
        }
      }

      // Aggiorna le statistiche dell'utente
      await _updateUserStats(userId, jobId, shorts.length, status);

      print('[FirebaseJobService] Job saved successfully: $jobId for user $userId');
      print('[FirebaseJobService] Shorts count: ${shorts.length}');

    } catch (e) {
      print('[FirebaseJobService] Error saving job: $e');
      rethrow;
    }
  }

  /// Aggiorna le informazioni di un job esistente
  static Future<void> updateJobStatus({
    required String jobId,
    required String status,
    List<Map<String, dynamic>>? shorts,
    double? cost,
    String? renderId,
    String? renderStatus,
    String? renderUrl,
    int? renderSize,
    Map<String, dynamic>? error,
  }) async {
    try {
      if (_currentUser == null) return;

      final String userId = _currentUser!.uid;
      final DatabaseReference jobRef = _database
          .child('users')
          .child(userId)
          .child('videos')
          .child(jobId);

      final Map<String, dynamic> updateData = {
        'status': status,
        'updated_at': ServerValue.timestamp,
        'updated_date': DateTime.now().toIso8601String(),
      };

      if (cost != null) {
        updateData['cost'] = cost;
      }

      if (shorts != null) {
        updateData['shorts_count'] = shorts.length;
        
        // Aggiorna i dettagli dei shorts
        final DatabaseReference shortsRef = jobRef.child('shorts');
        await shortsRef.remove(); // Rimuovi i vecchi shorts
        
        for (int i = 0; i < shorts.length; i++) {
          final Map<String, dynamic> shortData = {
            'id': shorts[i]['id'] ?? i,
            'title': shorts[i]['title'] ?? 'Short ${i + 1}',
            'start_time': shorts[i]['startTime'] ?? shorts[i]['start'],
            'end_time': shorts[i]['endTime'] ?? shorts[i]['end'],
            'duration': _calculateDuration(
              shorts[i]['startTime'] ?? shorts[i]['start'],
              shorts[i]['endTime'] ?? shorts[i]['end'],
            ),
            'description': shorts[i]['description'] ?? '',
            'transcript': shorts[i]['transcript'] ?? shorts[i]['text'] ?? '',
            'preview_url': shorts[i]['cropFileUrl'] ?? '', // URL del video ritagliato
            'reason': shorts[i]['reason'] ?? '', // Motivo della selezione (solo per AI-generated)
            'start_id': shorts[i]['startId'], // Indice di inizio nella trascrizione
            'end_id': shorts[i]['endId'], // Indice di fine nella trascrizione
            'updated_at': ServerValue.timestamp,
            'updated_date': DateTime.now().toIso8601String(),
          };

          await shortsRef.child(i.toString()).set(shortData);
        }
      }

      if (renderId != null) {
        updateData['render_id'] = renderId;
        updateData['render_status'] = renderStatus ?? 'pending';
        if (renderUrl != null) {
          updateData['render_url'] = renderUrl;
        }
        if (renderSize != null) {
          updateData['render_size'] = renderSize;
        }
      }

      if (error != null) {
        updateData['error'] = error;
      }

      await jobRef.update(updateData);

      print('[FirebaseJobService] Job updated: $jobId, status: $status');

    } catch (e) {
      print('[FirebaseJobService] Error updating job: $e');
      rethrow;
    }
  }

  /// Recupera tutti i job di un utente
  static Future<List<Map<String, dynamic>>> getUserJobs() async {
    try {
      if (_currentUser == null) return [];

      final String userId = _currentUser!.uid;
      final DatabaseReference jobsRef = _database
          .child('users')
          .child(userId)
          .child('videos');

      final snapshot = await jobsRef.get();
      
      if (!snapshot.exists) return [];

      final Map<dynamic, dynamic> jobsData = snapshot.value as Map<dynamic, dynamic>;
      final List<Map<String, dynamic>> jobs = [];

      jobsData.forEach((key, value) {
        if (value is Map) {
          jobs.add(Map<String, dynamic>.from(value));
        }
      });

      // Ordina per data di creazione (più recenti prima)
      jobs.sort((a, b) {
        final aTime = a['created_at'] ?? 0;
        final bTime = b['created_at'] ?? 0;
        return bTime.compareTo(aTime);
      });

      return jobs;

    } catch (e) {
      print('[FirebaseJobService] Error getting user jobs: $e');
      return [];
    }
  }

  /// Recupera tutti i job per un utente specifico (esplicito)
  static Future<List<Map<String, dynamic>>> getJobsForUserId(String userId) async {
    try {
      final DatabaseReference jobsRef = _database
          .child('users')
          .child(userId)
          .child('videos');

      final snapshot = await jobsRef.get();
      if (!snapshot.exists) return [];

      final Map<dynamic, dynamic> jobsData = snapshot.value as Map<dynamic, dynamic>;
      final List<Map<String, dynamic>> jobs = [];

      jobsData.forEach((key, value) {
        if (value is Map) {
          final job = Map<String, dynamic>.from(value);
          // Traccia anche l'owner per usi cross-utente
          job['owner_user_id'] = userId;
          jobs.add(job);
        }
      });

      jobs.sort((a, b) {
        final aTime = a['created_at'] ?? 0;
        final bTime = b['created_at'] ?? 0;
        return bTime.compareTo(aTime);
      });

      return jobs;
    } catch (e) {
      print('[FirebaseJobService] Error getting jobs for user $userId: $e');
      return [];
    }
  }

  /// Aggiorna un job per un utente specifico (esplicito)
  static Future<void> updateJobStatusForUser({
    required String userId,
    required String jobId,
    required String status,
    List<Map<String, dynamic>>? shorts,
    double? cost,
    String? renderId,
    String? renderStatus,
    String? renderUrl,
    int? renderSize,
    Map<String, dynamic>? error,
  }) async {
    try {
      final DatabaseReference jobRef = _database
          .child('users')
          .child(userId)
          .child('videos')
          .child(jobId);

      final Map<String, dynamic> updateData = {
        'status': status,
        'updated_at': ServerValue.timestamp,
        'updated_date': DateTime.now().toIso8601String(),
      };

      if (cost != null) {
        updateData['cost'] = cost;
      }

      if (shorts != null) {
        updateData['shorts_count'] = shorts.length;

        final DatabaseReference shortsRef = jobRef.child('shorts');
        await shortsRef.remove();

        for (int i = 0; i < shorts.length; i++) {
          final Map<String, dynamic> shortData = {
            'id': shorts[i]['id'] ?? i,
            'title': shorts[i]['title'] ?? 'Short ${i + 1}',
            'start_time': shorts[i]['startTime'] ?? shorts[i]['start'],
            'end_time': shorts[i]['endTime'] ?? shorts[i]['end'],
            'duration': _calculateDuration(
              shorts[i]['startTime'] ?? shorts[i]['start'],
              shorts[i]['endTime'] ?? shorts[i]['end'],
            ),
            'description': shorts[i]['description'] ?? '',
            'transcript': shorts[i]['transcript'] ?? shorts[i]['text'] ?? '',
            'preview_url': shorts[i]['cropFileUrl'] ?? '',
            'reason': shorts[i]['reason'] ?? '',
            'start_id': shorts[i]['startId'],
            'end_id': shorts[i]['endId'],
            'updated_at': ServerValue.timestamp,
            'updated_date': DateTime.now().toIso8601String(),
          };

          await shortsRef.child(i.toString()).set(shortData);
        }
      }

      if (renderId != null) {
        updateData['render_id'] = renderId;
        updateData['render_status'] = renderStatus ?? 'pending';
        if (renderUrl != null) {
          updateData['render_url'] = renderUrl;
        }
        if (renderSize != null) {
          updateData['render_size'] = renderSize;
        }
      }

      if (error != null) {
        updateData['error'] = error;
      }

      await jobRef.update(updateData);
      print('[FirebaseJobService] Job updated for $userId: $jobId, status: $status');
    } catch (e) {
      print('[FirebaseJobService] Error updating job for user $userId: $e');
      rethrow;
    }
  }

  /// Recupera un job specifico
  static Future<Map<String, dynamic>?> getJob(String jobId) async {
    try {
      if (_currentUser == null) return null;

      final String userId = _currentUser!.uid;
      final DatabaseReference jobRef = _database
          .child('users')
          .child(userId)
          .child('videos')
          .child(jobId);

      final snapshot = await jobRef.get();
      
      if (!snapshot.exists) return null;

      return Map<String, dynamic>.from(snapshot.value as Map);

    } catch (e) {
      print('[FirebaseJobService] Error getting job: $e');
      return null;
    }
  }

  /// Elimina un job
  static Future<void> deleteJob(String jobId) async {
    try {
      if (_currentUser == null) return;

      final String userId = _currentUser!.uid;
      final DatabaseReference jobRef = _database
          .child('users')
          .child(userId)
          .child('videos')
          .child(jobId);

      await jobRef.remove();

      print('[FirebaseJobService] Job deleted: $jobId');

    } catch (e) {
      print('[FirebaseJobService] Error deleting job: $e');
      rethrow;
    }
  }

  /// Calcola la durata di un short
  static int _calculateDuration(dynamic startTime, dynamic endTime) {
    try {
      final start = startTime is int ? startTime.toDouble() : double.tryParse(startTime.toString()) ?? 0.0;
      final end = endTime is int ? endTime.toDouble() : double.tryParse(endTime.toString()) ?? 0.0;
      
      final duration = end - start;
      return duration > 0 ? duration.round() : 0;
    } catch (e) {
      print('[FirebaseJobService] Error calculating duration: $e');
      return 0;
    }
  }

  /// Aggiorna le statistiche dell'utente
  static Future<void> _updateUserStats(String userId, String jobId, int shortsCount, String status) async {
    try {
      final DatabaseReference statsRef = _database
          .child('users')
          .child(userId)
          .child('profile')
          .child('swiftia_stats');

      // Aggiorna il conteggio totale dei job
      final snapshot = await statsRef.child('total_jobs').get();
      int currentJobs = 0;
      if (snapshot.exists && snapshot.value != null) {
        currentJobs = int.tryParse(snapshot.value.toString()) ?? 0;
      }

      // Aggiorna il conteggio dei job completati
      final completedSnapshot = await statsRef.child('completed_jobs').get();
      int completedJobs = 0;
      if (completedSnapshot.exists && completedSnapshot.value != null) {
        completedJobs = int.tryParse(completedSnapshot.value.toString()) ?? 0;
      }

      // Aggiorna il conteggio totale dei shorts
      final shortsSnapshot = await statsRef.child('total_shorts').get();
      int totalShorts = 0;
      if (shortsSnapshot.exists && shortsSnapshot.value != null) {
        totalShorts = int.tryParse(shortsSnapshot.value.toString()) ?? 0;
      }

      // Aggiorna le statistiche
      await statsRef.update({
        'total_jobs': currentJobs + 1,
        'completed_jobs': status == 'COMPLETED' ? completedJobs + 1 : completedJobs,
        'total_shorts': totalShorts + shortsCount,
        'last_job_id': jobId,
        'last_job_date': ServerValue.timestamp,
        'last_update': ServerValue.timestamp,
      });

      print('[FirebaseJobService] User stats updated for $userId');

    } catch (e) {
      print('[FirebaseJobService] Error updating user stats: $e');
    }
  }
}
