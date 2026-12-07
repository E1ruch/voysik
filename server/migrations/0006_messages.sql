ALTER TABLE channels ADD COLUMN last_event_sequence bigint NOT NULL DEFAULT 0;

CREATE TABLE messages (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    channel_id uuid NOT NULL REFERENCES channels(id) ON DELETE CASCADE,
    author_id uuid NOT NULL REFERENCES users(id),
    author_name text NOT NULL CHECK (char_length(author_name) BETWEEN 1 AND 40),
    client_message_id text NOT NULL CHECK (char_length(client_message_id) BETWEEN 1 AND 128),
    body text NOT NULL CHECK (char_length(body) BETWEEN 1 AND 2000),
    created_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    sequence bigint NOT NULL CHECK (sequence > 0),
    UNIQUE (channel_id, author_id, client_message_id),
    UNIQUE (channel_id, sequence)
);

CREATE TABLE channel_events (
    channel_id uuid NOT NULL REFERENCES channels(id) ON DELETE CASCADE,
    sequence bigint NOT NULL CHECK (sequence > 0),
    event_type text NOT NULL,
    message_id uuid NOT NULL,
    PRIMARY KEY (channel_id, sequence)
);
