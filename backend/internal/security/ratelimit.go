package security

import (
	"encoding/json"
	"net"
	"net/http"
	"net/netip"
	"net/url"
	"strings"
	"sync"
	"time"
)

type bucket struct {
	tokens   float64
	lastSeen time.Time
}

// Limiter is a bounded, thread-safe token-bucket rate limiter suitable for
// per-IP and per-device throttling without unbounded memory growth.
type Limiter struct {
	mu           sync.Mutex
	ratePerSec   float64
	burst        float64
	maxEntries   int
	staleAfter   time.Duration
	buckets      map[string]*bucket
	lastCleanup  time.Time
	cleanupEvery time.Duration
}

func NewLimiter(ratePerSec float64, burst int, staleAfter time.Duration) *Limiter {
	if ratePerSec <= 0 {
		ratePerSec = 1
	}
	if burst <= 0 {
		burst = 1
	}
	if staleAfter <= 0 {
		staleAfter = 5 * time.Minute
	}
	return &Limiter{
		ratePerSec:   ratePerSec,
		burst:        float64(burst),
		maxEntries:   50000,
		staleAfter:   staleAfter,
		buckets:      make(map[string]*bucket),
		lastCleanup:  time.Now(),
		cleanupEvery: time.Minute,
	}
}

// Allow consumes one token for key and reports whether the request is permitted.
func (l *Limiter) Allow(key string) bool {
	now := time.Now()
	l.mu.Lock()
	defer l.mu.Unlock()

	if now.Sub(l.lastCleanup) >= l.cleanupEvery || len(l.buckets) >= l.maxEntries {
		l.cleanupLocked(now)
	}

	b, ok := l.buckets[key]
	if !ok {
		if len(l.buckets) >= l.maxEntries {
			// Fail safe under extreme cardinality flood without exhausting RAM.
			return false
		}
		l.buckets[key] = &bucket{
			tokens:   l.burst - 1,
			lastSeen: now,
		}
		return true
	}

	elapsed := now.Sub(b.lastSeen).Seconds()
	b.lastSeen = now
	b.tokens += elapsed * l.ratePerSec
	if b.tokens > l.burst {
		b.tokens = l.burst
	}
	if b.tokens < 1 {
		return false
	}
	b.tokens -= 1
	return true
}

func (l *Limiter) cleanupLocked(now time.Time) {
	l.lastCleanup = now
	cutoff := now.Add(-l.staleAfter)
	for k, b := range l.buckets {
		if b.lastSeen.Before(cutoff) {
			delete(l.buckets, k)
		}
	}
}

// RateLimitByIP throttles incoming HTTP requests per client IP address.
func RateLimitByIP(limiter *Limiter) func(http.Handler) http.Handler {
	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			if limiter != nil && !limiter.Allow(ClientIP(r)) {
				w.Header().Set("Content-Type", "application/json")
				w.Header().Set("Retry-After", "5")
				w.WriteHeader(http.StatusTooManyRequests)
				_ = json.NewEncoder(w).Encode(map[string]any{
					"error": map[string]any{
						"code":    "RATE_LIMITED",
						"message": "Too many requests. Please slow down and try again.",
						"details": map[string]any{},
					},
				})
				return
			}
			next.ServeHTTP(w, r)
		})
	}
}

// SecurityHeaders adds baseline defensive HTTP headers to every API response.
func SecurityHeaders(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		h := w.Header()
		h.Set("X-Content-Type-Options", "nosniff")
		h.Set("X-Frame-Options", "DENY")
		h.Set("Referrer-Policy", "no-referrer")
		h.Set("X-XSS-Protection", "0")
		next.ServeHTTP(w, r)
	})
}

// MaxBodyBytes caps incoming request body size to mitigate memory exhaustion attacks.
func MaxBodyBytes(limit int64) func(http.Handler) http.Handler {
	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			if r.Body != nil {
				r.Body = http.MaxBytesReader(w, r.Body, limit)
			}
			next.ServeHTTP(w, r)
		})
	}
}

var (
	trustedProxyMu       sync.RWMutex
	trustedProxyPrefixes []netip.Prefix
)

// ConfigureTrustedProxies registers proxy IPs/CIDRs allowed to supply X-Forwarded-For / X-Real-IP.
// When empty (default), forwarding headers are ignored to prevent rate-limit spoofing.
func ConfigureTrustedProxies(entries []string) {
	prefixes := make([]netip.Prefix, 0, len(entries))
	for _, raw := range entries {
		s := strings.TrimSpace(raw)
		if s == "" {
			continue
		}
		if p, err := netip.ParsePrefix(s); err == nil {
			prefixes = append(prefixes, p)
			continue
		}
		if addr, err := netip.ParseAddr(s); err == nil {
			bits := 32
			if addr.Is6() {
				bits = 128
			}
			prefixes = append(prefixes, netip.PrefixFrom(addr, bits))
		}
	}
	trustedProxyMu.Lock()
	trustedProxyPrefixes = prefixes
	trustedProxyMu.Unlock()
}

func isTrustedProxy(remoteHost string) bool {
	addr, err := netip.ParseAddr(strings.TrimSpace(remoteHost))
	if err != nil {
		return false
	}
	addr = addr.Unmap()
	trustedProxyMu.RLock()
	defer trustedProxyMu.RUnlock()
	for _, p := range trustedProxyPrefixes {
		if p.Contains(addr) {
			return true
		}
	}
	return false
}

// ClientIP extracts a normalized client IP for rate limiting keys.
// Forwarding headers (X-Forwarded-For / X-Real-IP) are trusted ONLY when the direct
// peer (r.RemoteAddr) matches a configured trusted proxy IP or CIDR.
func ClientIP(r *http.Request) string {
	remoteHost := r.RemoteAddr
	if host, _, err := net.SplitHostPort(r.RemoteAddr); err == nil && host != "" {
		remoteHost = host
	}
	if isTrustedProxy(remoteHost) {
		if fwd := strings.TrimSpace(r.Header.Get("X-Forwarded-For")); fwd != "" {
			if idx := strings.IndexByte(fwd, ','); idx > 0 {
				return strings.TrimSpace(fwd[:idx])
			}
			return fwd
		}
		if xri := strings.TrimSpace(r.Header.Get("X-Real-IP")); xri != "" {
			return xri
		}
	}
	return remoteHost
}

// ValidateWSOrigin enforces mobile-safe CSWSH protection for WebSocket upgrades:
//   - Requests WITHOUT an Origin header (Flutter mobile, ESP32/embedded clients) are allowed.
//   - Browser requests WITH an Origin header must match allowedOrigins (if configured)
//     or the request's own Host header.
func ValidateWSOrigin(r *http.Request, allowedOrigins []string) bool {
	origin := strings.TrimSpace(r.Header.Get("Origin"))
	if origin == "" {
		return true
	}
	parsed, err := url.Parse(origin)
	if err != nil || parsed.Host == "" {
		return false
	}
	if len(allowedOrigins) > 0 {
		for _, allowed := range allowedOrigins {
			a := strings.TrimSpace(allowed)
			if a == "" {
				continue
			}
			if strings.EqualFold(a, origin) || strings.EqualFold(a, parsed.Host) {
				return true
			}
		}
		return false
	}
	return strings.EqualFold(parsed.Host, r.Host)
}
