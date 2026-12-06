package main

import (
	"context"
	"log/slog"
	"net/http"
	"os"
	"os/signal"
	"syscall"

	"github.com/prometheus/client_golang/prometheus/promhttp"

	"kestrelmoor.internal/notification-consumer/internal/config"
	"kestrelmoor.internal/notification-consumer/internal/consumer"
	"kestrelmoor.internal/notification-consumer/internal/contacts"
	"kestrelmoor.internal/notification-consumer/internal/events"
	"kestrelmoor.internal/notification-consumer/internal/notify"
)

func main() {
	logger := slog.New(slog.NewJSONHandler(os.Stdout, nil))
	slog.SetDefault(logger)

	env := os.Getenv("APP_ENV")
	cfg, err := config.Load("config", env)
	if err != nil {
		logger.Error("config", "err", err)
		os.Exit(1)
	}

	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()

	templates, err := notify.LoadTemplates("templates")
	if err != nil {
		logger.Error("templates", "err", err)
		os.Exit(1)
	}
	decoder := events.NewDecoder(cfg.Kafka.SchemaRegistry)
	directory := contacts.NewClient(cfg.CustomerService.BaseURL, cfg.CustomerService.TimeoutMs)
	email := notify.NewEmailSender(cfg.SMTP.Host, cfg.SMTP.Port, cfg.SMTP.From)
	sms := notify.NewSMSSender(cfg.SMS.BaseURL, cfg.SMS.SenderID, os.Getenv(cfg.SMS.APIKeyEnv))

	handler := consumer.NewHandler(decoder, directory, email, sms, templates)
	dlq := consumer.NewDeadLetter(cfg.Kafka.Brokers)
	defer dlq.Close()

	go func() {
		mux := http.NewServeMux()
		mux.Handle("/metrics", promhttp.Handler())
		mux.HandleFunc("/healthz", func(w http.ResponseWriter, _ *http.Request) { w.WriteHeader(http.StatusOK) })
		if err := http.ListenAndServe(cfg.MetricsAddr, mux); err != nil && err != http.ErrServerClosed {
			logger.Error("metrics server", "err", err)
		}
	}()

	logger.Info("starting", "env", env, "topics", cfg.Kafka.Topics)
	if err := consumer.Run(ctx, cfg.Kafka, handler, dlq); err != nil {
		logger.Error("consumer stopped", "err", err)
		os.Exit(1)
	}
}
