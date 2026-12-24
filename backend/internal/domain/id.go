package domain

import (
	"crypto/rand"
	"crypto/sha256"
	"encoding/hex"
	"fmt"
	"math/big"
	"time"

	"github.com/oklog/ulid/v2"
)

const base62Alphabet = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
const shortAlphabet = "0123456789abcdefghijklmnopqrstuvwxyz"

// NewULID returns a readable prefixed ULID (e.g. usr_01JFX..., var_01JFX...).
func NewULID(prefix string) string {
	ms := ulid.Timestamp(time.Now().UTC())
	id, err := ulid.New(ms, rand.Reader)
	if err != nil {
		// Fallback to monotonic pseudo-random only if crypto/rand fails unexpectedly.
		return prefix + "_" + ulid.Make().String()
	}
	return prefix + "_" + id.String()
}

// NewShortID returns a compact prefixed lowercase ID (e.g. prj_7k29xm, dev_9f4a21c).
func NewShortID(prefix string, length int) string {
	if length <= 0 {
		length = 6
	}
	buf := make([]byte, length)
	max := big.NewInt(int64(len(shortAlphabet)))
	for i := 0; i < length; i++ {
		n, err := rand.Int(rand.Reader, max)
		if err != nil {
			buf[i] = shortAlphabet[0]
			continue
		}
		buf[i] = shortAlphabet[n.Int64()]
	}
	return prefix + "_" + string(buf)
}

// NewSecretToken generates a one-time 32-char base62 secret prefixed with prefix
// (e.g. jk_dev_<32-base62> or jk_prj_<32-base62>) along with its SHA-256 hex hash and last4.
func NewSecretToken(prefix string) (raw string, hash string, last4 string, err error) {
	const tokenLen = 32
	buf := make([]byte, tokenLen)
	max := big.NewInt(int64(len(base62Alphabet)))
	for i := 0; i < tokenLen; i++ {
		n, randErr := rand.Int(rand.Reader, max)
		if randErr != nil {
			return "", "", "", fmt.Errorf("generate secret token: %w", randErr)
		}
		buf[i] = base62Alphabet[n.Int64()]
	}
	body := string(buf)
	raw = prefix + "_" + body
	hash = SHA256Hex(raw)
	last4 = body[len(body)-4:]
	return raw, hash, last4, nil
}

// SHA256Hex returns lowercase hexadecimal SHA-256 digest of input.
func SHA256Hex(input string) string {
	sum := sha256.Sum256([]byte(input))
	return hex.EncodeToString(sum[:])
}
