-- /*
-- * Copyright © 2026 Devin B. Royal. All Rights Reserved. | Status: Active Engineering
-- */

CREATE TABLE IF NOT EXISTS system_events (id INTEGER PRIMARY KEY, event_type TEXT, description TEXT, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP);
CREATE TABLE IF NOT EXISTS targets (id INTEGER PRIMARY KEY, url TEXT UNIQUE, added_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP);
CREATE TABLE IF NOT EXISTS findings (id INTEGER PRIMARY KEY, target_id INTEGER, module TEXT, severity TEXT, raw_data TEXT, hash TEXT UNIQUE, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP);
CREATE TABLE IF NOT EXISTS ai_hypotheses (id INTEGER PRIMARY KEY, findings_ref TEXT, hypothesis TEXT, score INTEGER, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP);

-- /*
-- * End Copyright © 2026 Devin B. Royal. All Rights Reserved.
-- */
