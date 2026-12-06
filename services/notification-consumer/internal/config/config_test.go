package config

import (
	"os"
	"path/filepath"
	"testing"
)

func write(t *testing.T, dir, name, body string) {
	t.Helper()
	if err := os.WriteFile(filepath.Join(dir, name), []byte(body), 0o600); err != nil {
		t.Fatal(err)
	}
}

func TestEnvFileOverridesTopics(t *testing.T) {
	dir := t.TempDir()
	write(t, dir, "application.yml", "kafka:\n  topics: [a, b]\nsmtp:\n  port: 25\n")
	write(t, dir, "application-x.yml", "kafka:\n  topics: [c]\n")
	cfg, err := Load(dir, "x")
	if err != nil {
		t.Fatal(err)
	}
	if len(cfg.Kafka.Topics) != 1 || cfg.Kafka.Topics[0] != "c" {
		t.Fatalf("topics = %v", cfg.Kafka.Topics)
	}
	if cfg.SMTP.Port != 25 {
		t.Fatalf("base value lost: %d", cfg.SMTP.Port)
	}
}

func TestNoTopicsIsAnError(t *testing.T) {
	dir := t.TempDir()
	write(t, dir, "application.yml", "smtp:\n  port: 25\n")
	if _, err := Load(dir, ""); err == nil {
		t.Fatal("expected an error")
	}
}
