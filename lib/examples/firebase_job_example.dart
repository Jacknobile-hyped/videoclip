// Esempio di utilizzo del FirebaseJobService
// Questo file mostra come utilizzare il servizio per gestire i job Swiftia salvati in Firebase

import '../services/firebase_job_service.dart';

class FirebaseJobExample {
  
  /// Esempio: Recupera tutti i job di un utente
  static Future<void> getAllUserJobs() async {
    try {
      print('=== RECUPERO TUTTI I JOB DELL\'UTENTE ===');
      
      final jobs = await FirebaseJobService.getUserJobs();
      
      print('Trovati ${jobs.length} job:');
      
      for (int i = 0; i < jobs.length; i++) {
        final job = jobs[i];
        print('\n--- Job ${i + 1} ---');
        print('ID: ${job['job_id']}');
        print('Nome: ${job['job_name']}');
        print('Stato: ${job['status']}');
        print('Video YouTube: ${job['youtube_url']}');
        print('Preset: ${job['preset']}');
        print('Shorts generati: ${job['shorts_count']}');
        print('Data creazione: ${job['created_date']}');
        
        if (job['render_url'] != null) {
          print('Video renderizzato: ${job['render_url']}');
          print('Dimensione: ${job['render_size']} bytes');
        }
        
        if (job['error'] != null) {
          print('Errore: ${job['error']['message']}');
        }
      }
      
    } catch (e) {
      print('Errore nel recupero dei job: $e');
    }
  }
  
  /// Esempio: Recupera un job specifico
  static Future<void> getSpecificJob(String jobId) async {
    try {
      print('=== RECUPERO JOB SPECIFICO ===');
      print('Job ID: $jobId');
      
      final job = await FirebaseJobService.getJob(jobId);
      
      if (job == null) {
        print('Job non trovato');
        return;
      }
      
      print('\n--- Dettagli Job ---');
      print('ID: ${job['job_id']}');
      print('Nome: ${job['job_name']}');
      print('Stato: ${job['status']}');
      print('Video YouTube: ${job['youtube_url']}');
      print('Preset: ${job['preset']}');
      print('Shorts generati: ${job['shorts_count']}');
      print('Data creazione: ${job['created_date']}');
      print('Ultimo aggiornamento: ${job['updated_date']}');
      
      // Mostra i dettagli dei shorts se presenti
      if (job['shorts'] != null) {
        print('\n--- Shorts Generati ---');
        final shorts = job['shorts'] as Map;
        shorts.forEach((key, short) {
          print('Short $key:');
          print('  Titolo: ${short['title']}');
          print('  Inizio: ${short['start_time']}s');
          print('  Fine: ${short['end_time']}s');
          print('  Durata: ${short['duration']}s');
          if (short['description'] != null) {
            print('  Descrizione: ${short['description']}');
          }
        });
      }
      
      // Mostra informazioni di rendering se presenti
      if (job['render_id'] != null) {
        print('\n--- Informazioni Rendering ---');
        print('Render ID: ${job['render_id']}');
        print('Stato rendering: ${job['render_status']}');
        if (job['render_url'] != null) {
          print('URL video: ${job['render_url']}');
          print('Dimensione: ${job['render_size']} bytes');
        }
      }
      
      // Mostra errori se presenti
      if (job['error'] != null) {
        print('\n--- Errore ---');
        print('Messaggio: ${job['error']['message']}');
        print('Codice: ${job['error']['code']}');
        print('Timestamp: ${job['error']['timestamp']}');
      }
      
    } catch (e) {
      print('Errore nel recupero del job: $e');
    }
  }
  
  /// Esempio: Filtra i job per stato
  static Future<void> getJobsByStatus(String status) async {
    try {
      print('=== RECUPERO JOB PER STATO ===');
      print('Stato richiesto: $status');
      
      final allJobs = await FirebaseJobService.getUserJobs();
      final filteredJobs = allJobs.where((job) => job['status'] == status).toList();
      
      print('Trovati ${filteredJobs.length} job con stato "$status":');
      
      for (int i = 0; i < filteredJobs.length; i++) {
        final job = filteredJobs[i];
        print('\n--- Job ${i + 1} ---');
        print('ID: ${job['job_id']}');
        print('Nome: ${job['job_name']}');
        print('Video YouTube: ${job['youtube_url']}');
        print('Data creazione: ${job['created_date']}');
      }
      
    } catch (e) {
      print('Errore nel filtro dei job: $e');
    }
  }
  
  /// Esempio: Statistiche dei job
  static Future<void> getJobStatistics() async {
    try {
      print('=== STATISTICHE JOB ===');
      
      final allJobs = await FirebaseJobService.getUserJobs();
      
      if (allJobs.isEmpty) {
        print('Nessun job trovato');
        return;
      }
      
      // Conta per stato
      final statusCount = <String, int>{};
      int totalShorts = 0;
      int completedRenders = 0;
      int failedJobs = 0;
      
      for (final job in allJobs) {
        final status = job['status'] as String;
        statusCount[status] = (statusCount[status] ?? 0) + 1;
        
        totalShorts += job['shorts_count'] ?? 0;
        
        if (status == 'FAILED') {
          failedJobs++;
        }
        
        if (job['render_url'] != null) {
          completedRenders++;
        }
      }
      
      print('Totale job: ${allJobs.length}');
      print('Totale shorts generati: $totalShorts');
      print('Video renderizzati: $completedRenders');
      print('Job falliti: $failedJobs');
      
      print('\n--- Distribuzione per Stato ---');
      statusCount.forEach((status, count) {
        print('$status: $count');
      });
      
      // Job più recente
      final mostRecent = allJobs.first;
      print('\n--- Job Più Recente ---');
      print('ID: ${mostRecent['job_id']}');
      print('Nome: ${mostRecent['job_name']}');
      print('Stato: ${mostRecent['status']}');
      print('Data: ${mostRecent['created_date']}');
      
    } catch (e) {
      print('Errore nel calcolo delle statistiche: $e');
    }
  }
  
  /// Esempio: Elimina un job
  static Future<void> deleteJob(String jobId) async {
    try {
      print('=== ELIMINAZIONE JOB ===');
      print('Job ID da eliminare: $jobId');
      
      await FirebaseJobService.deleteJob(jobId);
      
      print('Job eliminato con successo');
      
    } catch (e) {
      print('Errore nell\'eliminazione del job: $e');
    }
  }
  
  /// Esempio: Workflow completo di gestione job
  static Future<void> completeJobManagementWorkflow() async {
    try {
      print('=== WORKFLOW COMPLETO GESTIONE JOB ===\n');
      
      // 1. Recupera tutti i job
      print('1. Recupero tutti i job...');
      final allJobs = await FirebaseJobService.getUserJobs();
      print('   Trovati ${allJobs.length} job\n');
      
      if (allJobs.isEmpty) {
        print('Nessun job trovato. Crea un job prima di eseguire questo esempio.');
        return;
      }
      
      // 2. Mostra statistiche
      print('2. Calcolo statistiche...');
      await getJobStatistics();
      print('');
      
      // 3. Filtra job completati
      print('3. Filtro job completati...');
      await getJobsByStatus('COMPLETED');
      print('');
      
      // 4. Mostra dettagli del primo job
      print('4. Dettagli del primo job...');
      final firstJob = allJobs.first;
      await getSpecificJob(firstJob['job_id']);
      print('');
      
      print('=== WORKFLOW COMPLETATO ===');
      
    } catch (e) {
      print('Errore nel workflow: $e');
    }
  }
}

// Funzione principale per eseguire gli esempi
void main() async {
  print('=== ESEMPI FIREBASE JOB SERVICE ===\n');
  
  // Esegui esempi singoli
  // await FirebaseJobExample.getAllUserJobs();
  // await FirebaseJobExample.getSpecificJob('YOUR_JOB_ID');
  // await FirebaseJobExample.getJobsByStatus('COMPLETED');
  // await FirebaseJobExample.getJobStatistics();
  // await FirebaseJobExample.deleteJob('YOUR_JOB_ID');
  
  // Esegui workflow completo
  await FirebaseJobExample.completeJobManagementWorkflow();
  
  print('\n=== ESEMPI COMPLETATI ===');
}
