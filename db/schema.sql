-- ==========================================
-- 1. ESTENSIONI E CONFIGURAZIONE
-- ==========================================
CREATE EXTENSION IF NOT EXISTS vector;       -- Ricerca semantica
CREATE EXTENSION IF NOT EXISTS pg_trgm;     -- Ricerca fuzzy (per i typo nei nomi)
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ==========================================
-- 2. UTENTI E SESSIONI (JWT & Agno)
-- ==========================================
CREATE TABLE IF NOT EXISTS users (
    id SERIAL PRIMARY KEY,
    username TEXT UNIQUE NOT NULL,
    password_hash TEXT NOT NULL,          -- Hash della password (BCrypt/Argon2)
    email TEXT UNIQUE NOT NULL,           -- Spesso necessaria per JWT/Recupero
    
    -- RUOLI E PERMESSI
    is_admin BOOLEAN DEFAULT FALSE,       -- Solo chi ha TRUE può POST/PUT su piatti e ristoranti
    
    -- CONTESTO UTENTE (Per Logica RAG/Calcoli)
    current_planet TEXT DEFAULT 'Terra',
    affiliation TEXT NOT NULL,            -- Obbligatoria: 'Andromeda', 'Naturalisti', etc.
    
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    last_login TIMESTAMP WITH TIME ZONE
);

-- Inserimento del primo Super Admin manuale (da fare una volta creato il DB)
-- INSERT INTO users (username, password_hash, email, is_admin, affiliation) 
-- VALUES ('gran_maestro', 'hash_criptato_qui', 'admin@galaxy.it', TRUE, 'Ordine Superiore');


-- Tabella per Agno PostgresAgentStorage
CREATE TABLE IF NOT EXISTS chat_history (
    session_id TEXT PRIMARY KEY,
    user_id INTEGER REFERENCES users(id),
    -- Agno salva lo stato dell'agente (messaggi, tool calls, memoria) qui
    data JSONB, 
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- ==========================================
-- 3. RISTORANTI E LICENZE (Dati Strutturati)
-- ==========================================
CREATE TABLE IF NOT EXISTS restaurants (
    id SERIAL PRIMARY KEY,
    name TEXT UNIQUE NOT NULL,
    chef_name TEXT,
    planet TEXT NOT NULL,
    -- Licenze dal Manuale di Sirius Cosmo (Grado 0-5)
    license_p_grade INTEGER DEFAULT 0, -- Psionica
    license_t_grade INTEGER DEFAULT 0, -- Temporale
    license_g_grade INTEGER DEFAULT 0, -- Gravitazionale
    ltk_grade INTEGER DEFAULT 1        -- Livello Sviluppo Tecnologico (I-VI)
);

-- ==========================================
-- 4. PIATTI (Hybrid Search: SQL + Vector)
-- ==========================================
CREATE TABLE IF NOT EXISTS dishes (
    id SERIAL PRIMARY KEY,
    restaurant_id INTEGER REFERENCES restaurants(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    ingredients TEXT[] NOT NULL,  -- Per query esatte: "con Chocobo Wings"
    techniques TEXT[] NOT NULL,   -- Per query esatte: "senza Decostruzione"
    description TEXT,
    -- Embedding per gestire sinonimi o descrizioni vaghe (es: "qualcosa di simile al pollo")
    embedding vector(768)         -- Dimensioni per Gemini 'text-embedding-004'
);

-- Indici per performance
CREATE INDEX idx_dishes_ingredients ON dishes USING GIN (ingredients);
CREATE INDEX idx_dishes_techniques ON dishes USING GIN (techniques);
CREATE INDEX idx_dishes_embedding ON dishes USING hnsw (embedding vector_cosine_ops);
CREATE INDEX idx_dishes_name_trgm ON dishes USING gin (name gin_trgm_ops);

-- ==========================================
-- 5. MANUALE DI SIRIUS COSMO & LEGGI (RAG)
-- ==========================================
CREATE TABLE IF NOT EXISTS legal_knowledge (
    id SERIAL PRIMARY KEY,
    topic TEXT,                 -- Es: 'Licenze', 'Ordini', 'Tecniche'
    content TEXT NOT NULL,      -- Testo del manuale/legge
    embedding vector(768),      -- Embedding del chunk
    metadata JSONB              -- Es: {"page": 2, "order": "Andromeda"}
);

CREATE INDEX idx_legal_embedding ON legal_knowledge USING hnsw (embedding vector_cosine_ops);

-- ==========================================
-- 6. NAVIGAZIONE INTERSTELLARE
-- ==========================================
CREATE TABLE IF NOT EXISTS planet_distances (
    planet_a TEXT,
    planet_b TEXT,
    distance_ly FLOAT NOT NULL,
    PRIMARY KEY (planet_a, planet_b)
);

-- ==========================================
-- 7. VISTA DI SUPPORTO PER L'AGENTE
-- ==========================================
-- Questa vista permette ad Agno di interrogare tutto il contesto del piatto in una sola volta
CREATE OR REPLACE VIEW v_dishes_full_details AS
    SELECT 
        d.id AS dish_id,
        d.name AS dish_name,
        d.ingredients,
        d.techniques,
        d.description,
        r.name AS restaurant_name,
        r.planet AS restaurant_planet,
        r.chef_name,
        r.license_p_grade,
        r.license_t_grade,
        r.license_g_grade,
        r.ltk_grade
    FROM dishes d
    JOIN restaurants r ON d.restaurant_id = r.id;
