package main

import (
	"bufio"
	"bytes"
	"context"
	"encoding/binary"
	"encoding/json"
	"flag"
	"fmt"
	"io"
	"math/rand"
	"net"
	"os"
	"sort"
	"sync"
	"sync/atomic"
	"time"

	"github.com/justlynk/backend/internal/auth"
	"github.com/justlynk/backend/internal/database"
	"github.com/justlynk/backend/internal/domain"
	"go.mongodb.org/mongo-driver/v2/bson"
)

type deviceCred struct {
	ID        string `json:"id"`
	ProjectID string `json:"project_id"`
	Secret    string `json:"secret"`
}

type fixtureFile struct {
	UserID       string       `json:"user_id"`
	AccessToken  string       `json:"access_token"`
	RefreshToken string       `json:"refresh_token"`
	ProjectID    string       `json:"project_id"`
	ProjectIDs   []string     `json:"project_ids"`
	HTTPDevice   deviceCred   `json:"http_device"`
	MQTTDevices  []deviceCred `json:"mqtt_devices"`
}

func main() {
	mode := flag.String("mode", "bench", "seed | bench")
	mongoURI := flag.String("mongo-uri", "mongodb://justlynk:justlynk_dev_pass@127.0.0.1:27017/justlynk_audit_test?authSource=admin", "MongoDB URI for staging audit DB")
	mongoDB := flag.String("mongo-db", "justlynk_audit_test", "MongoDB database name (MUST NOT be prod)")
	jwtSecret := flag.String("jwt-secret", "audit-only-jwt-secret-min-32-bytes-key!", "JWT secret matching audit server")
	fixturesPath := flag.String("fixtures", "audit_fixtures.json", "Path to fixture JSON file")
	mqttAddr := flag.String("mqtt-addr", "127.0.0.1:11883", "Embedded MQTT broker address")
	numDevices := flag.Int("devices", 150, "Number of concurrent MQTT devices")
	durationSec := flag.Int("duration", 10, "Sustained publish phase duration in seconds")
	ratePerDev := flag.Float64("rate", 4.0, "Telemetry publishes per second per device")
	stormWaves := flag.Int("storm-waves", 3, "Reconnect storm waves")
	flag.Parse()

	if *mongoDB == "justlynk" {
		fmt.Fprintln(os.Stderr, "REFUSING to run audit tool against production database 'justlynk'")
		os.Exit(1)
	}

	if *mode == "seed" {
		if err := seedFixtures(*mongoURI, *mongoDB, *jwtSecret, *fixturesPath, *numDevices); err != nil {
			fmt.Fprintf(os.Stderr, "seed failed: %v\n", err)
			os.Exit(1)
		}
		return
	}

	raw, err := os.ReadFile(*fixturesPath)
	if err != nil {
		fmt.Fprintf(os.Stderr, "read fixtures: %v\n", err)
		os.Exit(1)
	}
	var fix fixtureFile
	if err := json.Unmarshal(raw, &fix); err != nil {
		fmt.Fprintf(os.Stderr, "parse fixtures: %v\n", err)
		os.Exit(1)
	}

	devs := fix.MQTTDevices
	if *numDevices < len(devs) {
		devs = devs[:*numDevices]
	}

	res := runMQTTBench(*mqttAddr, devs, time.Duration(*durationSec)*time.Second, *ratePerDev, *stormWaves)
	enc := json.NewEncoder(os.Stdout)
	enc.SetIndent("", "  ")
	_ = enc.Encode(res)
}

func seedFixtures(uri, dbName, jwtSecret, outPath string, numMQTT int) error {
	ctx, cancel := context.WithTimeout(context.Background(), 30*time.Second)
	defer cancel()

	db, err := database.Connect(ctx, uri, dbName)
	if err != nil {
		return err
	}
	defer db.Disconnect(context.Background())

	if err := db.EnsureSchema(ctx, 30); err != nil {
		return err
	}

	// Clean previous audit seed cleanly.
	for _, col := range []string{
		database.ColUsers,
		database.ColRefreshTokens,
		database.ColProjects,
		database.ColDevices,
		database.ColVariables,
		database.ColDashboards,
		database.ColAutomations,
		database.ColEventLogs,
	} {
		_, _ = db.DB.Collection(col).DeleteMany(ctx, bson.M{})
	}

	now := time.Now().UTC()
	user := domain.User{
		ID:            "usr_audit_01",
		Email:         "audit@justlynk.local",
		Name:          "Audit Load User",
		OAuthProvider: "google",
		OAuthSubject:  "google-audit-sub-01",
		Preferences:   domain.UserPreferences{Theme: "dark", AccentColor: "#FFFFFF", TempUnit: "C", PushEnabled: false},
		FCMTokens:     []string{},
		CreatedAt:     now,
		UpdatedAt:     now,
	}
	if _, err := db.DB.Collection(database.ColUsers).InsertOne(ctx, user); err != nil {
		return err
	}

	// Create 6 projects so GET /projects exercises realistic N+1 vs aggregated device counting.
	projectIDs := make([]string, 0, 6)
	for i := 0; i < 6; i++ {
		pid := fmt.Sprintf("prj_audit_%02d", i+1)
		projectIDs = append(projectIDs, pid)
		_, keyHash, keyLast4, _ := domain.NewSecretToken("jk_prj")
		prj := domain.Project{
			ID:          pid,
			OwnerID:     user.ID,
			Name:        fmt.Sprintf("Audit Project %d", i+1),
			Description: "Staging load test project",
			Icon:        "chip",
			ProjectKey: domain.ProjectKey{
				Hash:      keyHash,
				Last4:     keyLast4,
				Scopes:    []string{"telemetry:write", "command:read"},
				CreatedAt: now,
			},
			Settings: domain.ProjectSettings{
				AllowedProtocols:  []string{"mqtt", "http", "ws"},
				OfflineTimeoutSec: 120,
			},
			CreatedAt: now,
			UpdatedAt: now,
		}
		if _, err := db.DB.Collection(database.ColProjects).InsertOne(ctx, prj); err != nil {
			return err
		}

		// Seed dashboard + variables on each project.
		varDocs := []any{
			domain.Variable{
				ID: domain.NewULID("var"), ProjectID: pid, OwnerID: user.ID,
				Identifier: "temperature", Label: "Temperature", DataType: "float",
				AccessMode: "rw", Unit: "°C", DefaultValue: 25.0, CurrentValue: 25.0,
				LastUpdatedBy: user.ID, CreatedAt: now, UpdatedAt: now,
			},
			domain.Variable{
				ID: domain.NewULID("var"), ProjectID: pid, OwnerID: user.ID,
				Identifier: "humidity", Label: "Humidity", DataType: "integer",
				AccessMode: "telemetry_only", Unit: "%", DefaultValue: int64(60), CurrentValue: int64(60),
				LastUpdatedBy: user.ID, CreatedAt: now, UpdatedAt: now,
			},
			domain.Variable{
				ID: domain.NewULID("var"), ProjectID: pid, OwnerID: user.ID,
				Identifier: "pump_status", Label: "Pump", DataType: "boolean",
				AccessMode: "rw", Unit: "", DefaultValue: false, CurrentValue: false,
				LastUpdatedBy: user.ID, CreatedAt: now, UpdatedAt: now,
			},
		}
		if _, err := db.DB.Collection(database.ColVariables).InsertMany(ctx, varDocs); err != nil {
			return err
		}
		dash := domain.Dashboard{
			ID: domain.NewULID("dsh"), ProjectID: pid, OwnerID: user.ID, GridColumns: 2,
			Widgets: []domain.DashboardWidget{
				{ID: "wdg_01", Type: "value", Label: "Temp", VariableKey: "temperature", Layout: domain.WidgetLayout{X: 0, Y: 0, W: 1, H: 1}},
				{ID: "wdg_02", Type: "gauge", Label: "Humidity", VariableKey: "humidity", Layout: domain.WidgetLayout{X: 1, Y: 0, W: 1, H: 1}},
				{ID: "wdg_03", Type: "switch", Label: "Pump", VariableKey: "pump_status", Layout: domain.WidgetLayout{X: 0, Y: 1, W: 2, H: 1}},
			},
			UpdatedAt: now,
		}
		if _, err := db.DB.Collection(database.ColDashboards).InsertOne(ctx, dash); err != nil {
			return err
		}
	}

	mainPID := projectIDs[0]

	// Seed 1 dedicated HTTP ingest device marked online.
	rawHTTPSec, hashHTTPSec, last4HTTPSec, _ := domain.NewSecretToken("jk_dev")
	httpDev := domain.Device{
		ID: "dev_audit_http", ProjectID: mainPID, OwnerID: user.ID,
		Name: "Audit HTTP Device", HardwareTag: "ESP32", SecretHash: hashHTTPSec,
		SecretLast4: last4HTTPSec, Status: "online", LastSeenAt: &now, CreatedAt: now,
	}
	protoHTTP := "http"
	httpDev.ActiveProtocol = &protoHTTP
	if _, err := db.DB.Collection(database.ColDevices).InsertOne(ctx, httpDev); err != nil {
		return err
	}

	// Seed MQTT devices spread across projects (primary load on mainPID).
	mqttCreds := make([]deviceCred, 0, numMQTT)
	devDocs := make([]any, 0, numMQTT)
	protoMQTT := "mqtt"
	for i := 0; i < numMQTT; i++ {
		pid := projectIDs[i%len(projectIDs)]
		did := fmt.Sprintf("dev_aud_%04d", i+1)
		rawSec, hashSec, last4Sec, _ := domain.NewSecretToken("jk_dev")
		devDocs = append(devDocs, domain.Device{
			ID: did, ProjectID: pid, OwnerID: user.ID,
			Name: fmt.Sprintf("Sim ESP32 %04d", i+1), HardwareTag: "ESP32",
			SecretHash: hashSec, SecretLast4: last4Sec,
			Status: "online", ActiveProtocol: &protoMQTT, LastSeenAt: &now, CreatedAt: now,
		})
		mqttCreds = append(mqttCreds, deviceCred{ID: did, ProjectID: pid, Secret: rawSec})
	}
	if len(devDocs) > 0 {
		if _, err := db.DB.Collection(database.ColDevices).InsertMany(ctx, devDocs); err != nil {
			return err
		}
	}

	jwtSvc := auth.NewJWTService(jwtSecret, 60, 30)
	accessTok, err := jwtSvc.SignAccessToken(user.ID, user.Email)
	if err != nil {
		return err
	}
	rawRef, hashRef, err := jwtSvc.GenerateRefreshToken()
	if err != nil {
		return err
	}
	_, err = db.DB.Collection(database.ColRefreshTokens).InsertOne(ctx, domain.RefreshToken{
		ID: domain.NewULID("rtk"), UserID: user.ID, TokenHash: hashRef,
		DeviceInfo: "Audit Bench", ExpiresAt: jwtSvc.RefreshExpiresAt(now), CreatedAt: now,
	})
	if err != nil {
		return err
	}

	fix := fixtureFile{
		UserID:       user.ID,
		AccessToken:  accessTok,
		RefreshToken: rawRef,
		ProjectID:    mainPID,
		ProjectIDs:   projectIDs,
		HTTPDevice:   deviceCred{ID: httpDev.ID, ProjectID: mainPID, Secret: rawHTTPSec},
		MQTTDevices:  mqttCreds,
	}
	b, _ := json.MarshalIndent(fix, "", "  ")
	if err := os.WriteFile(outPath, b, 0o600); err != nil {
		return err
	}
	fmt.Printf("Seeded %s: %d projects, %d MQTT devices, 1 HTTP device\n", dbName, len(projectIDs), len(mqttCreds))
	return nil
}

type benchSummary struct {
	Devices           int     `json:"devices"`
	DurationSec       float64 `json:"duration_sec"`
	ConnectedOK       int64   `json:"connected_ok"`
	ConnectErrors     int64   `json:"connect_errors"`
	PublishedOK       int64   `json:"published_ok"`
	PublishErrors     int64   `json:"publish_errors"`
	MsgsPerSec        float64 `json:"msgs_per_sec"`
	ConnectP50Ms      float64 `json:"connect_p50_ms"`
	ConnectP95Ms      float64 `json:"connect_p95_ms"`
	ConnectP99Ms      float64 `json:"connect_p99_ms"`
	PublishP50Ms      float64 `json:"publish_p50_ms"`
	PublishP95Ms      float64 `json:"publish_p95_ms"`
	PublishP99Ms      float64 `json:"publish_p99_ms"`
	StormWaves        int     `json:"storm_waves"`
	StormConnectOK    int64   `json:"storm_connect_ok"`
	StormConnectError int64   `json:"storm_connect_errors"`
}

func runMQTTBench(addr string, devs []deviceCred, duration time.Duration, rate float64, stormWaves int) benchSummary {
	var (
		connOK, connErr atomic.Int64
		pubOK, pubErr   atomic.Int64
		mu              sync.Mutex
		connLatMs       = make([]float64, 0, len(devs))
		pubLatMs        = make([]float64, 0, len(devs)*int(duration.Seconds()*rate+1))
	)

	startAll := time.Now()
	var wg sync.WaitGroup
	interval := time.Duration(float64(time.Second) / rate)
	if interval < 20*time.Millisecond {
		interval = 20 * time.Millisecond
	}

	// Phase 1: Sustained concurrent connections + telemetry publish.
	pubStart := time.Now()
	for i, d := range devs {
		wg.Add(1)
		go func(idx int, dev deviceCred) {
			defer wg.Done()
			// Small jitter to stagger initial SYN burst cleanly.
			time.Sleep(time.Duration(idx%25) * 8 * time.Millisecond)

			t0 := time.Now()
			conn, br, err := mqttDialConnect(addr, "bench_"+dev.ID, dev.ID, dev.Secret)
			lat := float64(time.Since(t0).Microseconds()) / 1000.0
			if err != nil {
				connErr.Add(1)
				return
			}
			connOK.Add(1)
			mu.Lock()
			connLatMs = append(connLatMs, lat)
			mu.Unlock()
			defer func() {
				_, _ = conn.Write([]byte{0xE0, 0x00}) // DISCONNECT
				_ = conn.Close()
			}()

			// Subscribe to command topic so broker tracks active subscription table.
			cmdTopic := fmt.Sprintf("justlynk/%s/%s/command", dev.ProjectID, dev.ID)
			if err := mqttSubscribe(conn, br, 1, cmdTopic); err != nil {
				pubErr.Add(1)
				return
			}

			telTopic := fmt.Sprintf("justlynk/%s/%s/telemetry", dev.ProjectID, dev.ID)
			deadline := pubStart.Add(duration)
			ticker := time.NewTicker(interval)
			defer ticker.Stop()

			for time.Now().Before(deadline) {
				payload := fmt.Sprintf(`{"temperature":%.1f,"humidity":%d}`, 22.0+rand.Float64()*10.0, 45+rand.Intn(35))
				pt0 := time.Now()
				if err := mqttPublishQoS0(conn, telTopic, []byte(payload)); err != nil {
					pubErr.Add(1)
					return
				}
				plat := float64(time.Since(pt0).Microseconds()) / 1000.0
				pubOK.Add(1)
				mu.Lock()
				pubLatMs = append(pubLatMs, plat)
				mu.Unlock()
				<-ticker.C
			}
		}(i, d)
	}
	wg.Wait()
	elapsed := time.Since(startAll).Seconds()

	// Phase 2: Reconnect storm (rapid simultaneous connect -> publish -> disconnect waves).
	var stormOK, stormErr atomic.Int64
	for w := 0; w < stormWaves; w++ {
		var swg sync.WaitGroup
		for _, dev := range devs {
			swg.Add(1)
			go func(d deviceCred) {
				defer swg.Done()
				conn, _, err := mqttDialConnect(addr, fmt.Sprintf("storm_%d_%s", w, d.ID), d.ID, d.Secret)
				if err != nil {
					stormErr.Add(1)
					return
				}
				telTopic := fmt.Sprintf("justlynk/%s/%s/telemetry", d.ProjectID, d.ID)
				_ = mqttPublishQoS0(conn, telTopic, []byte(`{"temperature":26.5}`))
				_, _ = conn.Write([]byte{0xE0, 0x00})
				_ = conn.Close()
				stormOK.Add(1)
			}(dev)
		}
		swg.Wait()
		time.Sleep(150 * time.Millisecond)
	}

	sort.Float64s(connLatMs)
	sort.Float64s(pubLatMs)
	return benchSummary{
		Devices:           len(devs),
		DurationSec:       round2(elapsed),
		ConnectedOK:       connOK.Load(),
		ConnectErrors:     connErr.Load(),
		PublishedOK:       pubOK.Load(),
		PublishErrors:     pubErr.Load(),
		MsgsPerSec:        round2(float64(pubOK.Load()) / elapsed),
		ConnectP50Ms:      percentile(connLatMs, 0.50),
		ConnectP95Ms:      percentile(connLatMs, 0.95),
		ConnectP99Ms:      percentile(connLatMs, 0.99),
		PublishP50Ms:      percentile(pubLatMs, 0.50),
		PublishP95Ms:      percentile(pubLatMs, 0.95),
		PublishP99Ms:      percentile(pubLatMs, 0.99),
		StormWaves:        stormWaves,
		StormConnectOK:    stormOK.Load(),
		StormConnectError: stormErr.Load(),
	}
}

func percentile(sorted []float64, p float64) float64 {
	if len(sorted) == 0 {
		return 0
	}
	idx := int(float64(len(sorted)-1) * p)
	return round2(sorted[idx])
}

func round2(v float64) float64 {
	return float64(int(v*100+0.5)) / 100
}

func encodeVarInt(n int) []byte {
	var out []byte
	for {
		b := byte(n % 128)
		n /= 128
		if n > 0 {
			b |= 0x80
		}
		out = append(out, b)
		if n == 0 {
			break
		}
	}
	return out
}

func encodeString(s string) []byte {
	b := make([]byte, 2+len(s))
	binary.BigEndian.PutUint16(b[0:2], uint16(len(s)))
	copy(b[2:], s)
	return b
}

func mqttDialConnect(addr, clientID, username, password string) (net.Conn, *bufio.Reader, error) {
	conn, err := net.DialTimeout("tcp", addr, 5*time.Second)
	if err != nil {
		return nil, nil, err
	}
	_ = conn.SetDeadline(time.Now().Add(5 * time.Second))

	var body bytes.Buffer
	body.Write(encodeString("MQTT"))
	body.WriteByte(0x04) // MQTT 3.1.1
	body.WriteByte(0xC2) // username + password + clean session
	body.Write([]byte{0x00, 0x3C})
	body.Write(encodeString(clientID))
	body.Write(encodeString(username))
	body.Write(encodeString(password))

	var pkt bytes.Buffer
	pkt.WriteByte(0x10)
	pkt.Write(encodeVarInt(body.Len()))
	pkt.Write(body.Bytes())

	if _, err := conn.Write(pkt.Bytes()); err != nil {
		_ = conn.Close()
		return nil, nil, err
	}
	br := bufio.NewReader(conn)
	ack := make([]byte, 4)
	if _, err := io.ReadFull(br, ack); err != nil {
		_ = conn.Close()
		return nil, nil, err
	}
	if ack[0] != 0x20 || ack[3] != 0x00 {
		_ = conn.Close()
		return nil, nil, fmt.Errorf("connack rejected rc=%d", ack[3])
	}
	_ = conn.SetDeadline(time.Time{})
	return conn, br, nil
}

func mqttSubscribe(conn net.Conn, br *bufio.Reader, pktID uint16, topic string) error {
	var body bytes.Buffer
	idBuf := make([]byte, 2)
	binary.BigEndian.PutUint16(idBuf, pktID)
	body.Write(idBuf)
	body.Write(encodeString(topic))
	body.WriteByte(0x00)

	var pkt bytes.Buffer
	pkt.WriteByte(0x82)
	pkt.Write(encodeVarInt(body.Len()))
	pkt.Write(body.Bytes())

	_ = conn.SetDeadline(time.Now().Add(5 * time.Second))
	if _, err := conn.Write(pkt.Bytes()); err != nil {
		return err
	}
	ack := make([]byte, 5)
	if _, err := io.ReadFull(br, ack); err != nil {
		return err
	}
	_ = conn.SetDeadline(time.Time{})
	if ack[0] != 0x90 || ack[4] == 0x80 {
		return fmt.Errorf("suback denied")
	}
	return nil
}

func mqttPublishQoS0(conn net.Conn, topic string, payload []byte) error {
	var body bytes.Buffer
	body.Write(encodeString(topic))
	body.Write(payload)

	var pkt bytes.Buffer
	pkt.WriteByte(0x30)
	pkt.Write(encodeVarInt(body.Len()))
	pkt.Write(body.Bytes())
	_ = conn.SetWriteDeadline(time.Now().Add(5 * time.Second))
	_, err := conn.Write(pkt.Bytes())
	return err
}
