package database

import (
	"context"
	"fmt"
	"slices"
	"time"

	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
	"go.mongodb.org/mongo-driver/v2/mongo/options"
	"go.mongodb.org/mongo-driver/v2/mongo/readpref"
)

// Collection names locked to docs/DB_SCHEMA.md.
const (
	ColUsers            = "users"
	ColRefreshTokens    = "refresh_tokens"
	ColProjects         = "projects"
	ColDevices          = "devices"
	ColVariables        = "variables"
	ColDashboards       = "dashboards"
	ColTelemetryHistory = "telemetry_history"
	ColAutomations      = "automations"
	ColEventLogs        = "event_logs"
)

type MongoDB struct {
	Client *mongo.Client
	DB     *mongo.Database
}

// Connect establishes a tuned MongoDB driver v2 connection pool (default 150 max conns).
func Connect(ctx context.Context, uri, dbName string) (*MongoDB, error) {
	return ConnectWithPool(ctx, uri, dbName, 150)
}

// ConnectWithPool establishes a tuned MongoDB driver v2 connection pool and verifies connectivity with Ping.
func ConnectWithPool(ctx context.Context, uri, dbName string, maxPoolSize uint64) (*MongoDB, error) {
	if maxPoolSize < 10 {
		maxPoolSize = 150
	}
	opts := options.Client().
		ApplyURI(uri).
		SetMaxPoolSize(maxPoolSize).
		SetMinPoolSize(10).
		SetMaxConnecting(16).
		SetMaxConnIdleTime(2 * time.Minute).
		SetServerSelectionTimeout(5 * time.Second)
	client, err := mongo.Connect(opts)
	if err != nil {
		return nil, fmt.Errorf("mongo connect: %w", err)
	}
	pingCtx, cancel := context.WithTimeout(ctx, 10*time.Second)
	defer cancel()
	if err := client.Ping(pingCtx, readpref.Primary()); err != nil {
		_ = client.Disconnect(ctx)
		return nil, fmt.Errorf("mongo ping: %w", err)
	}
	return &MongoDB{
		Client: client,
		DB:     client.Database(dbName),
	}, nil
}

// Disconnect closes the underlying MongoDB client pool gracefully.
func (m *MongoDB) Disconnect(ctx context.Context) error {
	if m == nil || m.Client == nil {
		return nil
	}
	return m.Client.Disconnect(ctx)
}

// EnsureSchema creates the telemetry_history Time Series collection and all indexes
// specified in docs/DB_SCHEMA.md. Safe to run idempotently on every server start.
func (m *MongoDB) EnsureSchema(ctx context.Context, retentionDays int) error {
	if retentionDays <= 0 {
		retentionDays = 30
	}
	retentionSec := int64(retentionDays) * 86400

	existing, err := m.DB.ListCollectionNames(ctx, bson.D{})
	if err != nil {
		return fmt.Errorf("list collections: %w", err)
	}

	if !slices.Contains(existing, ColTelemetryHistory) {
		tsOpts := options.TimeSeries().
			SetTimeField("ts").
			SetMetaField("meta").
			SetGranularity("seconds")
		createOpts := options.CreateCollection().
			SetTimeSeriesOptions(tsOpts).
			SetExpireAfterSeconds(retentionSec)
		if err := m.DB.CreateCollection(ctx, ColTelemetryHistory, createOpts); err != nil {
			return fmt.Errorf("create %s time series: %w", ColTelemetryHistory, err)
		}
	}

	indexSpecs := []struct {
		col    string
		models []mongo.IndexModel
	}{
		{
			col: ColUsers,
			models: []mongo.IndexModel{
				{
					Keys:    bson.D{{Key: "oauth_provider", Value: 1}, {Key: "oauth_subject", Value: 1}},
					Options: options.Index().SetUnique(true),
				},
				{
					Keys:    bson.D{{Key: "email", Value: 1}},
					Options: options.Index().SetUnique(true),
				},
			},
		},
		{
			col: ColRefreshTokens,
			models: []mongo.IndexModel{
				{
					Keys:    bson.D{{Key: "token_hash", Value: 1}},
					Options: options.Index().SetUnique(true),
				},
				{
					Keys:    bson.D{{Key: "expires_at", Value: 1}},
					Options: options.Index().SetExpireAfterSeconds(0),
				},
			},
		},
		{
			col: ColProjects,
			models: []mongo.IndexModel{
				{
					Keys: bson.D{
						{Key: "owner_id", Value: 1},
						{Key: "last_telemetry_at", Value: -1},
						{Key: "updated_at", Value: -1},
					},
				},
			},
		},
		{
			col: ColDevices,
			models: []mongo.IndexModel{
				{Keys: bson.D{{Key: "project_id", Value: 1}, {Key: "owner_id", Value: 1}, {Key: "status", Value: 1}}},
				{
					Keys:    bson.D{{Key: "secret_hash", Value: 1}},
					Options: options.Index().SetUnique(true),
				},
				{Keys: bson.D{{Key: "status", Value: 1}, {Key: "last_seen_at", Value: 1}}},
			},
		},
		{
			col: ColVariables,
			models: []mongo.IndexModel{
				{
					Keys:    bson.D{{Key: "project_id", Value: 1}, {Key: "identifier", Value: 1}},
					Options: options.Index().SetUnique(true),
				},
			},
		},
		{
			col: ColDashboards,
			models: []mongo.IndexModel{
				{
					Keys:    bson.D{{Key: "project_id", Value: 1}},
					Options: options.Index().SetUnique(true),
				},
			},
		},
		{
			col: ColTelemetryHistory,
			models: []mongo.IndexModel{
				{
					Keys: bson.D{
						{Key: "meta.project_id", Value: 1},
						{Key: "meta.variable_key", Value: 1},
						{Key: "ts", Value: -1},
					},
				},
			},
		},
		{
			col: ColAutomations,
			models: []mongo.IndexModel{
				{Keys: bson.D{{Key: "project_id", Value: 1}, {Key: "enabled", Value: 1}}},
			},
		},
		{
			col: ColEventLogs,
			models: []mongo.IndexModel{
				{Keys: bson.D{{Key: "project_id", Value: 1}, {Key: "ts", Value: -1}}},
				{Keys: bson.D{{Key: "project_id", Value: 1}, {Key: "type", Value: 1}, {Key: "ts", Value: -1}}},
				{
					Keys:    bson.D{{Key: "ts", Value: 1}},
					Options: options.Index().SetExpireAfterSeconds(int32(retentionSec)),
				},
			},
		},
	}

	for _, spec := range indexSpecs {
		if _, err := m.DB.Collection(spec.col).Indexes().CreateMany(ctx, spec.models); err != nil {
			return fmt.Errorf("create indexes for %s: %w", spec.col, err)
		}
	}

	return nil
}
