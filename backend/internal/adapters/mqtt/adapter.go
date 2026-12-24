package mqttadapter

import (
	"bytes"
	"context"
	"crypto/tls"
	"encoding/json"
	"errors"
	"fmt"
	"log/slog"
	"net"
	"sync"
	"time"

	"github.com/justlynk/backend/internal/auth"
	"github.com/justlynk/backend/internal/domain"
	"github.com/justlynk/backend/internal/engine"
	"github.com/justlynk/backend/internal/security"
	mqtt "github.com/mochi-mqtt/server/v2"
	"github.com/mochi-mqtt/server/v2/listeners"
	"github.com/mochi-mqtt/server/v2/packets"
)

const (
	maxMQTTPayloadBytes = 16 * 1024
	defaultMaxClients   = 5000
	maxClientIDLen      = 128
)

// Adapter wraps an embedded Mochi-MQTT broker with device auth, strict per-device
// topic ACL isolation, ClientID hijack protection, active session revocation,
// connection caps, pre-auth failure throttling, TLS support, and CommandRouter push.
type Adapter struct {
	server *mqtt.Server
	hook   *justlynkHook
	logger *slog.Logger
}

func NewAdapter(
	deviceAuth *auth.DeviceAuthenticator,
	telemetry *engine.TelemetryEngine,
	limiter *security.Limiter,
	logger *slog.Logger,
) (*Adapter, error) {
	if logger == nil {
		logger = slog.Default()
	}
	srv := mqtt.New(&mqtt.Options{
		InlineClient: true,
		Logger:       logger,
	})
	hook := &justlynkHook{
		deviceAuth: deviceAuth,
		telemetry:  telemetry,
		limiter:    limiter,
		maxClients: defaultMaxClients,
		logger:     logger,
		clients:    make(map[string]*auth.CachedDevice),
		clientRefs: make(map[string]*mqtt.Client),
	}
	if err := srv.AddHook(hook, nil); err != nil {
		return nil, fmt.Errorf("add mqtt hook: %w", err)
	}
	return &Adapter{
		server: srv,
		hook:   hook,
		logger: logger,
	}, nil
}

func (a *Adapter) SetMaxClients(max int) {
	if max <= 0 {
		return
	}
	a.hook.mu.Lock()
	a.hook.maxClients = max
	a.hook.mu.Unlock()
}

func (a *Adapter) SetAuthFailLimiter(lim *security.Limiter) {
	a.hook.mu.Lock()
	a.hook.authFailLimiter = lim
	a.hook.mu.Unlock()
}

// DisconnectDevice immediately drops all active MQTT client sessions bound to deviceID.
func (a *Adapter) DisconnectDevice(deviceID string) {
	var toStop []*mqtt.Client
	a.hook.mu.Lock()
	for id, dev := range a.hook.clients {
		if dev.DeviceID == deviceID {
			if cl := a.hook.clientRefs[id]; cl != nil {
				toStop = append(toStop, cl)
			}
			delete(a.hook.clients, id)
			delete(a.hook.clientRefs, id)
		}
	}
	a.hook.mu.Unlock()

	errRevoked := errors.New("device credentials revoked")
	for _, cl := range toStop {
		cl.Stop(errRevoked)
	}
}

// DisconnectProject immediately drops all active MQTT client sessions bound to projectID.
func (a *Adapter) DisconnectProject(projectID string) {
	var toStop []*mqtt.Client
	a.hook.mu.Lock()
	for id, dev := range a.hook.clients {
		if dev.ProjectID == projectID {
			if cl := a.hook.clientRefs[id]; cl != nil {
				toStop = append(toStop, cl)
			}
			delete(a.hook.clients, id)
			delete(a.hook.clientRefs, id)
		}
	}
	a.hook.mu.Unlock()

	errRevoked := errors.New("project revoked or protocol disabled")
	for _, cl := range toStop {
		cl.Stop(errRevoked)
	}
}

// Start binds a TCP listener on port (e.g. "1883") and begins serving MQTT traffic.
func (a *Adapter) Start(port string) error {
	tcp := listeners.NewTCP(listeners.Config{
		ID:      "justlynk-mqtt-tcp",
		Address: ":" + port,
	})
	if err := a.server.AddListener(tcp); err != nil {
		return fmt.Errorf("add mqtt listener: %w", err)
	}
	go func() {
		a.logger.Info("mqtt_broker_listening", "port", port)
		if err := a.server.Serve(); err != nil {
			a.logger.Error("mqtt_broker_error", "err", err)
		}
	}()
	return nil
}

// StartTLS attaches an encrypted MQTTS listener (e.g. :8883) when TLS cert/key files are provided.
func (a *Adapter) StartTLS(port, certFile, keyFile string) error {
	cert, err := tls.LoadX509KeyPair(certFile, keyFile)
	if err != nil {
		return fmt.Errorf("load mqtt tls keypair: %w", err)
	}
	tlsCfg := &tls.Config{
		MinVersion:   tls.VersionTLS12,
		Certificates: []tls.Certificate{cert},
	}
	l := listeners.NewTCP(listeners.Config{
		ID:        "justlynk-mqtt-tls",
		Address:   ":" + port,
		TLSConfig: tlsCfg,
	})
	if err := a.server.AddListener(l); err != nil {
		return fmt.Errorf("add mqtt tls listener: %w", err)
	}
	a.logger.Info("mqtt_tls_listener_registered", "port", port)
	return nil
}

// SendCommand publishes a command packet directly to `justlynk/{pid}/{did}/command`.
func (a *Adapter) SendCommand(projectID, deviceID string, cmd domain.DeviceCommand) error {
	payload, err := json.Marshal(cmd)
	if err != nil {
		return err
	}
	topic := commandTopic(projectID, deviceID)
	return a.server.Publish(topic, payload, false, 0)
}

func (a *Adapter) Close() error {
	return a.server.Close()
}

func telemetryTopic(projectID, deviceID string) string {
	return "justlynk/" + projectID + "/" + deviceID + "/telemetry"
}

func commandTopic(projectID, deviceID string) string {
	return "justlynk/" + projectID + "/" + deviceID + "/command"
}

// AllowTopicACL enforces strict exact-topic tenant isolation per device.
// Wildcards (+, #), $SYS/#, cross-project, cross-device, and write-to-command are denied.
func AllowTopicACL(dev *auth.CachedDevice, topic string, write bool) bool {
	if dev == nil {
		return false
	}
	if write {
		return topic == telemetryTopic(dev.ProjectID, dev.DeviceID)
	}
	return topic == commandTopic(dev.ProjectID, dev.DeviceID)
}

func remoteIPFromMQTT(raw string) string {
	if host, _, err := net.SplitHostPort(raw); err == nil && host != "" {
		return host
	}
	return raw
}

type justlynkHook struct {
	mqtt.HookBase
	deviceAuth      *auth.DeviceAuthenticator
	telemetry       *engine.TelemetryEngine
	limiter         *security.Limiter
	authFailLimiter *security.Limiter
	maxClients      int
	logger          *slog.Logger

	mu         sync.RWMutex
	clients    map[string]*auth.CachedDevice
	clientRefs map[string]*mqtt.Client
}

func (h *justlynkHook) ID() string { return "justlynk-auth-acl-ingest" }

func (h *justlynkHook) Provides(b byte) bool {
	return bytes.Contains([]byte{
		mqtt.OnConnectAuthenticate,
		mqtt.OnACLCheck,
		mqtt.OnPublish,
		mqtt.OnDisconnect,
	}, []byte{b})
}

func (h *justlynkHook) OnConnectAuthenticate(cl *mqtt.Client, pk packets.Packet) bool {
	if cl.Net.Inline {
		return true
	}
	if cl.ID == "" || len(cl.ID) > maxClientIDLen {
		return false
	}

	h.mu.RLock()
	maxClients := h.maxClients
	failLim := h.authFailLimiter
	existing := h.clients[cl.ID]
	currentCount := len(h.clients)
	h.mu.RUnlock()

	if existing == nil && currentCount >= maxClients {
		return false
	}

	deviceID := string(pk.Connect.Username)
	secret := string(pk.Connect.Password)

	// Block cross-device ClientID takeover before accepting connection.
	if existing != nil && existing.DeviceID != deviceID {
		return false
	}

	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()
	dev, err := h.deviceAuth.Authenticate(ctx, deviceID, secret, "mqtt")
	if err != nil {
		if failLim != nil {
			_ = failLim.Allow("mqttfail:" + remoteIPFromMQTT(cl.Net.Remote))
		}
		return false
	}

	// Re-check under write lock against race with another device claiming the same ClientID.
	h.mu.Lock()
	if cur := h.clients[cl.ID]; cur != nil && cur.DeviceID != dev.DeviceID {
		h.mu.Unlock()
		return false
	}
	if _, already := h.clients[cl.ID]; !already && len(h.clients) >= h.maxClients {
		h.mu.Unlock()
		return false
	}
	h.clients[cl.ID] = dev
	h.clientRefs[cl.ID] = cl
	h.mu.Unlock()
	return true
}

func (h *justlynkHook) OnACLCheck(cl *mqtt.Client, topic string, write bool) bool {
	if cl.Net.Inline {
		return true
	}
	h.mu.RLock()
	dev := h.clients[cl.ID]
	h.mu.RUnlock()
	return AllowTopicACL(dev, topic, write)
}

func (h *justlynkHook) OnPublish(cl *mqtt.Client, pk packets.Packet) (packets.Packet, error) {
	// Skip inline publishes from the server itself (e.g. SendCommand) to prevent loops.
	if cl.Net.Inline {
		return pk, nil
	}
	h.mu.RLock()
	dev := h.clients[cl.ID]
	h.mu.RUnlock()
	if dev == nil {
		return pk, packets.ErrRejectPacket
	}
	if !AllowTopicACL(dev, pk.TopicName, true) {
		return pk, packets.ErrRejectPacket
	}
	if len(pk.Payload) > maxMQTTPayloadBytes {
		return pk, packets.ErrRejectPacket
	}
	if h.limiter != nil && !h.limiter.Allow("dev:"+dev.DeviceID) {
		return pk, packets.ErrRejectPacket
	}

	values, err := parseMQTTValues(pk.Payload)
	if err != nil {
		return pk, packets.ErrRejectPacket
	}

	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()
	if _, err := h.telemetry.Ingest(ctx, domain.InternalTelemetry{
		ProjectID: dev.ProjectID,
		DeviceID:  dev.DeviceID,
		Protocol:  "mqtt",
		Values:    values,
		Timestamp: time.Now().UTC(),
	}); err != nil {
		h.logger.Warn("mqtt_telemetry_ingest_error", "device_id", dev.DeviceID, "err", err)
	}
	return pk, nil
}

func (h *justlynkHook) OnDisconnect(cl *mqtt.Client, _ error, _ bool) {
	h.mu.Lock()
	if h.clientRefs[cl.ID] == cl {
		delete(h.clients, cl.ID)
		delete(h.clientRefs, cl.ID)
	}
	h.mu.Unlock()
}

func parseMQTTValues(payload []byte) (map[string]any, error) {
	var raw map[string]any
	if err := json.Unmarshal(payload, &raw); err != nil {
		return nil, err
	}
	// Support both direct {"temperature": 27.4} (API_CONTRACT.md §5A) and wrapped {"values": {...}}.
	if nested, ok := raw["values"].(map[string]any); ok {
		if len(nested) > 64 {
			return nil, errors.New("too many fields")
		}
		return nested, nil
	}
	if len(raw) > 64 {
		return nil, errors.New("too many fields")
	}
	return raw, nil
}
