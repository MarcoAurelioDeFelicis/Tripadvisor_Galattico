## istruzioni di setup

1. Setting delle variabili d'ambiente:
   - Assicurati di avere un file .env che segue lo schema di:(`.env.template`)

2. Creazione del DB e ingestion dei dati:
   - Compose up = Scarica ed avvia un container basato su pgvector, Espone la porta, Inizializza automaticamente il DB
   - Esegui init_db (`src/db/init_db.py`) = Carica ed esegue src/db/schema.sql per definire tabelle, indici e vincoli di integrità , abilita l'estensione pgvector e prepara l'ambiente per l'ingestione dei dati
     
SE NON SONO PRESENTI I FILE (chunks_base.csv, chunks_with_embeddings.csv, structured_menu_db.json) O SE SI VUOLE RICREARLI:
   - Esegui gen_json_menu (`src/ingestion/gen_json_menu.py`) = Itera sulla cartella dei menu e crea un json unico mappando piatti e ristoranti, output file in (`src/dataset/structured_menu_db.json`)
   - Esegui gen_chunked_docs (`src/ingestion/gen_chunked_docs.py`) = estrae il testo dai file: (Codice Galattico.pdf, Manuale di Cucina.pdf) e lo chunkizza con Recursive Chunking preservando il contesto, output file in (`src/dataset/chunks_base.csv`)
   - Esegui embedding_chunks (`src/ingestion/embedding_chunks.py`) = usa text-embedding-004 di Google per mappare il significato semantico dei chunk in uno spazio vettoriale e ottimizza gli embedding con RETRIEVAL_DOCUMENT per essere cercati prossimamente all'interno di un vdb, output file in (`src/dataset/chunks_with_embeddings.csv`)

INGESTION:
   - Esegui ingest_menus (`src/ingestion/ingest_menus.py`) = Popola le tabelle (restaurants, dishes) nel db con i dati presenti nel JSON generto precedentemente
   - Esegui ingest_docs (`src/ingestion/ingest_docs.py`) = Carica dal chunks_with_embeddings.csv i chunks e i loro vettori nel DB + pgvector, popolando latabella legal_knowledge, usando TRUNCATE prima dell'inserimento, permettendo di rieseguire lo script più volte senza duplicare i dati
   - Esegui ingest_distances (`src/ingestion/ingest_distances.py`) = Trasforma una matrice di adiacenza complessa in dati relazionali per query SQL, opola la tabella (planet_distances), permettendo all'agente di calcolare rapidamente la distanza tra due punti o trovare i pianeti più vicini usando semplici clausole WHERE
     
--------------------------------------------------------------------------------------------------------------------------------------------------------------------

A questo punto è tutto pronto per runnare i file di test (test_flow.py , test_massiv_flow.py) per i test singoli o massivi facendo inferenza a catena seguendo il flow e prendendo le domande dal file (datasett/domande.csv), troverai il file dell'output del test massivo in (`dataset/test_results.csv`) nel formato richiesto (row_id, result) e gestisce errori di Rate Limiting con time.sleep.

MIGLIORAMENTI:
- Implementazione di logica di fallback del modello se si sollevano eccezioni di Rate Limit, usando un altor modello e definendolo nel file model.config
- Creazione di uno script per l'ingestion automatica, in modo da runnare un solo script per creazione, estrazione e popolamento dei file e tabelle necessarie al DB
- ~~ Creazione di un file di nodes_utils per (TOOLS_DEFINITION , TOOL_MAP) in modo da richiamare le variabili nei nodi che le richiedono ed avere na struttura del progetto più ordinata ~~
- Valutare un sistema hybrid_search con tsvector + pgvector per il tool di ricerca vettoriale.
- Creazione Servizio API, + crud per nuovi piatti e ristoranti
- Aggiungere un limite dinamico ai piatti e ristoranti che si estraggono
- Fix JSON respomse dei nodo di responder, "final_answer": Risposta LLM , "dish_ids": [ids dei piatti estratti]
- Creazione di Tabella user + crud
- get chat history
- Implementazione di sessioni jwt con refresh token
- utilizzo di get_cursor da db dove necessario
- mappare gli id delle ricette in db
   
