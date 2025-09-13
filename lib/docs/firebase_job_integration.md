# Integrazione Firebase per Job Swiftia

Questo documento descrive come funziona l'integrazione tra i job Swiftia e Firebase per salvare e gestire le informazioni dei videoclip generati.

## Struttura del Database Firebase

I job vengono salvati nel path: `users/{uid}/videos/{jobId}`

### Struttura di un Job

```json
{
  "job_id": "swiftia_job_123",
  "youtube_video_id": "dQw4w9WgXcQ",
  "youtube_url": "https://www.youtube.com/watch?v=dQw4w9WgXcQ",
  "job_name": "My Video Analysis",
  "status": "COMPLETED",
  "created_at": 1703123456789,
  "created_date": "2023-12-21T10:30:56.789Z",
  "updated_at": 1703123456789,
  "updated_date": "2023-12-21T10:30:56.789Z",
  "shorts_count": 3,
  "preset": "VIRAL",
  "service": "swiftia_ai",
  "render_id": "render_456",
  "render_status": "COMPLETED",
  "render_url": "https://example.com/video.mp4",
  "render_size": 15728640,
  "shorts": {
    "0": {
      "id": 1,
      "title": "Opening Hook",
      "start_time": 0.0,
      "end_time": 30.0,
      "duration": 30,
      "description": "Hook description",
      "transcript": "Transcript text...",
      "created_at": 1703123456789,
      "created_date": "2023-12-21T10:30:56.789Z"
    },
    "1": {
      "id": 2,
      "title": "Main Content",
      "start_time": 60.0,
      "end_time": 120.0,
      "duration": 60,
      "description": "Main content description",
      "transcript": "Main content transcript...",
      "created_at": 1703123456789,
      "created_date": "2023-12-21T10:30:56.789Z"
    }
  }
}
```

## Stati del Job

- **PROCESSING**: Job creato e in elaborazione
- **COMPLETED**: Job completato con successo, shorts generati
- **RENDERING**: Rendering del video in corso
- **FAILED**: Job fallito

## Stati del Rendering

- **PROCESSING**: Rendering in corso
- **COMPLETED**: Rendering completato con successo
- **FAILED**: Rendering fallito

## Servizio FirebaseJobService

### Metodi Principali

#### `saveSwiftiaJob()`
Salva un nuovo job in Firebase con tutte le informazioni.

```dart
await FirebaseJobService.saveSwiftiaJob(
  jobId: 'job_123',
  youtubeVideoId: 'dQw4w9WgXcQ',
  youtubeUrl: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
  jobName: 'My Video Analysis',
  status: 'PROCESSING',
  shorts: [],
  preset: 'VIRAL',
);
```

#### `updateJobStatus()`
Aggiorna lo stato di un job esistente.

```dart
await FirebaseJobService.updateJobStatus(
  jobId: 'job_123',
  status: 'COMPLETED',
  shorts: generatedShorts,
  renderId: 'render_456',
  renderStatus: 'COMPLETED',
  renderUrl: 'https://example.com/video.mp4',
  renderSize: 15728640,
);
```

#### `getUserJobs()`
Recupera tutti i job di un utente.

```dart
final jobs = await FirebaseJobService.getUserJobs();
```

#### `getJob()`
Recupera un job specifico.

```dart
final job = await FirebaseJobService.getJob('job_123');
```

#### `deleteJob()`
Elimina un job.

```dart
await FirebaseJobService.deleteJob('job_123');
```

## Integrazione nel VideoclipAI Page

Il servizio è integrato automaticamente nel `videoclipAI_page.dart`:

1. **Creazione Job**: Quando viene creato un job, viene salvato in Firebase
2. **Completamento Job**: Quando il job è completato, vengono salvati i shorts generati
3. **Rendering**: Quando viene avviato il rendering, viene aggiornato lo stato
4. **Completamento Rendering**: Quando il rendering è completato, viene salvato l'URL del video
5. **Gestione Errori**: Tutti gli errori vengono salvati in Firebase

## Flusso Completo

1. **Utente crea job** → Job salvato in Firebase con stato "PROCESSING"
2. **API Swiftia elabora** → Job aggiornato con shorts generati, stato "COMPLETED"
3. **Utente avvia rendering** → Job aggiornato con render_id, stato "RENDERING"
4. **Rendering completato** → Job aggiornato con URL video finale, stato "COMPLETED"

## Statistiche Utente

Il servizio aggiorna automaticamente le statistiche dell'utente in:
`users/{uid}/profile/swiftia_stats`

- `total_jobs`: Numero totale di job creati
- `completed_jobs`: Numero di job completati
- `total_shorts`: Numero totale di shorts generati
- `last_job_id`: ID dell'ultimo job
- `last_job_date`: Data dell'ultimo job

## Esempi di Utilizzo

Vedi `lib/examples/firebase_job_example.dart` per esempi completi di utilizzo del servizio.

## Configurazione Firebase

Assicurati che Firebase sia configurato correttamente nel progetto:

1. `firebase_options.dart` configurato
2. `FirebaseDatabase` inizializzato
3. `FirebaseAuth` configurato
4. Regole di sicurezza Firebase configurate per permettere lettura/scrittura

## Regole di Sicurezza Firebase

```json
{
  "rules": {
    "users": {
      "$uid": {
        "videos": {
          ".read": "auth != null && auth.uid == $uid",
          ".write": "auth != null && auth.uid == $uid"
        },
        "profile": {
          "swiftia_stats": {
            ".read": "auth != null && auth.uid == $uid",
            ".write": "auth != null && auth.uid == $uid"
          }
        }
      }
    }
  }
}
```

## Monitoraggio e Debug

Il servizio include logging dettagliato per monitorare le operazioni:

- Log di salvataggio job
- Log di aggiornamento stato
- Log di errori
- Log di statistiche

Controlla la console per i messaggi di debug che iniziano con `[FirebaseJobService]`.
