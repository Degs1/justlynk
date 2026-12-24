//go:build pprof

package main

import (
	"errors"
	"log/slog"
	"net"
	"net/http"
	"net/http/pprof"
	"os"
	"strings"
	"time"
)

func startOptionalPprof(logger *slog.Logger) {
	pprofAddr := strings.TrimSpace(os.Getenv("PPROF_ADDR"))
	if pprofAddr == "" {
		return
	}
	host, _, err := net.SplitHostPort(pprofAddr)
	if err != nil || (host != "127.0.0.1" && host != "localhost" && host != "::1") {
		logger.Warn("pprof_addr_rejected_must_be_loopback", "addr", pprofAddr)
		return
	}
	pprofMux := http.NewServeMux()
	pprofMux.HandleFunc("/debug/pprof/", pprof.Index)
	pprofMux.HandleFunc("/debug/pprof/cmdline", pprof.Cmdline)
	pprofMux.HandleFunc("/debug/pprof/profile", pprof.Profile)
	pprofMux.HandleFunc("/debug/pprof/symbol", pprof.Symbol)
	pprofMux.HandleFunc("/debug/pprof/trace", pprof.Trace)
	go func() {
		pprofSrv := &http.Server{
			Addr:              pprofAddr,
			Handler:           pprofMux,
			ReadHeaderTimeout: 5 * time.Second,
		}
		logger.Info("pprof_loopback_listening", "addr", pprofAddr)
		if err := pprofSrv.ListenAndServe(); err != nil && !errors.Is(err, http.ErrServerClosed) {
			logger.Warn("pprof_server_error", "err", err)
		}
	}()
}
