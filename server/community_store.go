package main

import (
	"context"
	"errors"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgtype"
)

func (s postgresStore) createCommunity(ctx context.Context, userID, name string) (community, error) {
	created := community{Name: name, Role: "owner"}
	err := pgx.BeginFunc(ctx, s.pool, func(tx pgx.Tx) error {
		if err := tx.QueryRow(ctx, "INSERT INTO communities (name) VALUES ($1) RETURNING id::text", name).Scan(&created.ID); err != nil {
			return err
		}
		_, err := tx.Exec(ctx, `
			INSERT INTO memberships (community_id, user_id, role)
			VALUES ($1::text::uuid, $2::text::uuid, $3)
		`, created.ID, userID, created.Role)
		return err
	})
	return created, err
}

func (s postgresStore) listCommunities(ctx context.Context, userID string) ([]community, error) {
	rows, err := s.pool.Query(ctx, `
		SELECT c.id::text, c.name, m.role
		FROM memberships m
		JOIN communities c ON c.id = m.community_id
		WHERE m.user_id = $1::text::uuid
		ORDER BY c.created_at, c.id
	`, userID)
	if err != nil {
		return nil, err
	}
	return pgx.CollectRows(rows, pgx.RowToStructByPos[community])
}

func (s postgresStore) withMembership(ctx context.Context, communityID pgtype.UUID, userID string, manage bool, action func(pgx.Tx) error) error {
	return pgx.BeginFunc(ctx, s.pool, func(tx pgx.Tx) error {
		var role string
		err := tx.QueryRow(ctx, `
			SELECT role FROM memberships WHERE community_id = $1 AND user_id = $2::text::uuid FOR SHARE
		`, communityID, userID).Scan(&role)
		if errors.Is(err, pgx.ErrNoRows) {
			return errCommunityNotFound
		}
		if err != nil {
			return err
		}
		if manage && role != "owner" && role != "admin" {
			return errCommunityForbidden
		}
		return action(tx)
	})
}
