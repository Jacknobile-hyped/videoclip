# 🔥 Applicare le Regole Firebase

## ⚠️ **PROBLEMA ATTUALE**
- L'admin non può eliminare l'organizzazione
- La nuova password non viene aggiornata nel database
- Errore: "Permission denied"

## 🔧 **SOLUZIONE**

### 1. **Applica le Regole Firebase**
Copia il contenuto del file `firebase_rules_simple.json` e applicalo nel Firebase Console:

1. Vai su [Firebase Console](https://console.firebase.google.com/)
2. Seleziona il tuo progetto
3. Vai su "Realtime Database" → "Rules"
4. Sostituisci le regole esistenti con:

```json
{
  "rules": {
    "users": {
      "$uid": {
        ".read": "$uid === auth.uid",
        ".write": "$uid === auth.uid",
        "organization": {
          ".read": "$uid === auth.uid",
          ".write": "$uid === auth.uid"
        }
      },
      "users": {
        ".read": "auth != null",
        ".write": "auth != null",
        "$orgId": {
          ".read": "auth != null",
          ".write": "auth != null",
          ".indexOn": ["code"],
          "members": {
            ".read": "auth != null",
            ".write": "auth != null",
            "$memberId": {
              ".read": "auth != null",
              ".write": "auth != null"
            }
          },
          "participants": {
            ".read": "auth != null",
            ".write": "auth != null",
            "$participantId": {
              ".read": "auth != null",
              ".write": "auth != null"
            }
          }
        }
      }
    }
  }
}
```

5. Clicca "Publish"

### 2. **Verifica le Operazioni**
Dopo aver applicato le regole, testa:
- ✅ Creazione organizzazione
- ✅ Join organizzazione
- ✅ Eliminazione organizzazione (admin)
- ✅ Generazione nuova password (admin)
- ✅ Espulsione membri (admin)
- ✅ Uscita organizzazione (membro)

### 3. **Debug**
Se il problema persiste, controlla:
1. **Console Firebase**: Vai su "Realtime Database" → "Data" per vedere se i dati vengono salvati
2. **Log Flutter**: Controlla la console per errori specifici
3. **Regole**: Verifica che le regole siano state pubblicate correttamente

## 🚀 **Dopo l'Applicazione**
Le funzionalità dovrebbero funzionare correttamente:
- L'admin può eliminare l'organizzazione
- La nuova password viene aggiornata nel database
- Tutti i membri ricevono il nuovo codice
