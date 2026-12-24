package auth

import (
	"context"
	"crypto/subtle"
	"errors"
	"slices"
	"sync"
	"time"

	"github.com/justlynk/backend/internal/database"
	"github.com/justlynk/backend/internal/domain"
	"go.mongodb.org/mongo-driver/v2/bson"
)

var (
	ErrDeviceAuthFailed = errors.New("invalid device credentials")
	ErrProtocolDisabled = errors.New("protocol is disabled for this project")
)

const (
	negativeCacheTTL      = 10 * time.Second
	maxNegativeCacheItems = 20000
)

// CachedDevice stores only the non-sensitive hash and routing metadata required
// to authenticate device packets at high throughput without hitting MongoDB each time.
type CachedDevice struct {
	DeviceID         string
	ProjectID        string
	OwnerID          string
	Name             string
	SecretHash       string
	AllowedProtocols []string
	ExpiresAt        time.Time
}

type DeviceAuthenticator struct {
	db              *database.MongoDB
	ttl             time.Duration
	mu              sync.RWMutex
	cache           map[string]*CachedDevice
	negCache        map[string]time.Time
	onRevokeDevice  []func(deviceID string)
	onRevokeProject []func(projectID string)
}

func NewDeviceAuthenticator(db *database.MongoDB, ttl time.Duration) *DeviceAuthenticator {
	if ttl <= 0 {
		ttl = 60 * time.Second
	}
	return &DeviceAuthenticator{
		db:       db,
		ttl:      ttl,
		cache:    make(map[string]*CachedDevice),
		negCache: make(map[string]time.Time),
	}
}

// OnRevokeDevice registers a callback invoked immediately when a device secret rotates or is deleted.
func (a *DeviceAuthenticator) OnRevokeDevice(fn func(deviceID string)) {
	a.mu.Lock()
	a.onRevokeDevice = append(a.onRevokeDevice, fn)
	a.mu.Unlock()
}

// OnRevokeProject registers a callback invoked when a project is deleted or its allowed protocols change.
func (a *DeviceAuthenticator) OnRevokeProject(fn func(projectID string)) {
	a.mu.Lock()
	a.onRevokeProject = append(a.onRevokeProject, fn)
	a.mu.Unlock()
}

// Authenticate verifies device_id + rawSecret using constant-time SHA-256 comparison,
// shields MongoDB from unknown-ID floods via a short negative cache, and enforces
// the project's allowed_protocols setting.
func (a *DeviceAuthenticator) Authenticate(ctx context.Context, deviceID, rawSecret, protocol string) (*CachedDevice, error) {
	if deviceID == "" || rawSecret == "" || len(deviceID) > 64 || len(rawSecret) > 128 {
		return nil, ErrDeviceAuthFailed
	}

	now := time.Now()
	a.mu.RLock()
	cached := a.cache[deviceID]
	negExp, isNeg := a.negCache[deviceID]
	a.mu.RUnlock()

	if isNeg && now.Before(negExp) {
		return nil, ErrDeviceAuthFailed
	}

	if cached == nil || now.After(cached.ExpiresAt) {
		var err error
		cached, err = a.loadFromDB(ctx, deviceID, now)
		if err != nil {
			a.mu.Lock()
			if len(a.negCache) >= maxNegativeCacheItems {
				for k, exp := range a.negCache {
					if now.After(exp) {
						delete(a.negCache, k)
					}
				}
			}
			if len(a.negCache) < maxNegativeCacheItems {
				a.negCache[deviceID] = now.Add(negativeCacheTTL)
			}
			a.mu.Unlock()
			return nil, ErrDeviceAuthFailed
		}
		a.mu.Lock()
		delete(a.negCache, deviceID)
		a.cache[deviceID] = cached
		a.mu.Unlock()
	}

	candidateHash := domain.SHA256Hex(rawSecret)
	if subtle.ConstantTimeCompare([]byte(candidateHash), []byte(cached.SecretHash)) != 1 {
		return nil, ErrDeviceAuthFailed
	}
	if len(cached.AllowedProtocols) > 0 && !slices.Contains(cached.AllowedProtocols, protocol) {
		return nil, ErrProtocolDisabled
	}
	return cached, nil
}

func (a *DeviceAuthenticator) loadFromDB(ctx context.Context, deviceID string, now time.Time) (*CachedDevice, error) {
	if a.db == nil {
		return nil, ErrDeviceAuthFailed
	}
	var dev domain.Device
	if err := a.db.DB.Collection(database.ColDevices).FindOne(ctx, bson.M{"_id": deviceID}).Decode(&dev); err != nil {
		return nil, err
	}
	var prj domain.Project
	if err := a.db.DB.Collection(database.ColProjects).FindOne(ctx, bson.M{"_id": dev.ProjectID}).Decode(&prj); err != nil {
		return nil, err
	}
	return &CachedDevice{
		DeviceID:         dev.ID,
		ProjectID:        dev.ProjectID,
		OwnerID:          dev.OwnerID,
		Name:             dev.Name,
		SecretHash:       dev.SecretHash,
		AllowedProtocols: prj.Settings.AllowedProtocols,
		ExpiresAt:        now.Add(a.ttl),
	}, nil
}

// InvalidateDevice evicts a device and disconnects any live MQTT/WS sessions immediately.
func (a *DeviceAuthenticator) InvalidateDevice(deviceID string) {
	a.mu.Lock()
	delete(a.cache, deviceID)
	delete(a.negCache, deviceID)
	cbs := slices.Clone(a.onRevokeDevice)
	a.mu.Unlock()

	for _, fn := range cbs {
		if fn != nil {
			fn(deviceID)
		}
	}
}

// InvalidateProject evicts all cached devices belonging to a project and notifies live adapters.
func (a *DeviceAuthenticator) InvalidateProject(projectID string) {
	a.mu.Lock()
	for id, dev := range a.cache {
		if dev.ProjectID == projectID {
			delete(a.cache, id)
		}
	}
	cbs := slices.Clone(a.onRevokeProject)
	a.mu.Unlock()

	for _, fn := range cbs {
		if fn != nil {
			fn(projectID)
		}
	}
}
