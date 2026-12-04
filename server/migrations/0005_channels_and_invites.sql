CREATE TABLE channels (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    community_id uuid NOT NULL REFERENCES communities(id) ON DELETE CASCADE,
    name text NOT NULL CHECK (char_length(name) BETWEEN 1 AND 40),
    type text NOT NULL CHECK (type IN ('text', 'voice')),
    created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX channels_community ON channels(community_id, created_at, id);

CREATE TABLE community_invites (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    community_id uuid NOT NULL REFERENCES communities(id) ON DELETE CASCADE,
    code_hash bytea NOT NULL UNIQUE CHECK (octet_length(code_hash) = 32),
    expires_at timestamptz NOT NULL,
    revoked_at timestamptz,
    max_uses integer NOT NULL CHECK (max_uses > 0),
    uses integer NOT NULL DEFAULT 0 CHECK (uses BETWEEN 0 AND max_uses)
);

CREATE INDEX community_invites_community ON community_invites(community_id);
