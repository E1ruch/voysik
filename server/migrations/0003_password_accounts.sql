CREATE TABLE password_accounts (
    user_id uuid PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    email text NOT NULL UNIQUE,
    salt bytea NOT NULL CHECK (octet_length(salt) = 16),
    digest bytea NOT NULL CHECK (octet_length(digest) = 32)
);

CREATE TABLE account_sessions (
    user_id uuid NOT NULL REFERENCES password_accounts(user_id) ON DELETE CASCADE,
    access_hash bytea NOT NULL UNIQUE,
    refresh_hash bytea PRIMARY KEY,
    access_expires_at timestamptz NOT NULL,
    expires_at timestamptz NOT NULL
);

CREATE INDEX account_sessions_expiry ON account_sessions(expires_at);
