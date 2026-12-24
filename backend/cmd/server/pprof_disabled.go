//go:build !pprof

package main

import "log/slog"

func startOptionalPprof(_ *slog.Logger) {}
