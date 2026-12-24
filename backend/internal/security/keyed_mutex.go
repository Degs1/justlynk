package security

import (
	"hash/fnv"
	"sync"
)

const numMutexStripes = 64

// KeyedMutex provides bounded striped locking by logical key (e.g. ownerID or projectID)
// to prevent TOCTOU quota-check races without unbounded per-key lock growth.
type KeyedMutex struct {
	stripes [numMutexStripes]sync.Mutex
}

func (k *KeyedMutex) Lock(key string) func() {
	h := fnv.New32a()
	_, _ = h.Write([]byte(key))
	idx := h.Sum32() % numMutexStripes
	k.stripes[idx].Lock()
	return k.stripes[idx].Unlock
}
