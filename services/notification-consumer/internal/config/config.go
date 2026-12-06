package config

import (
	"fmt"
	"os"
	"path/filepath"

	"gopkg.in/yaml.v3"
)

type Kafka struct {
	Brokers        []string `yaml:"brokers"`
	GroupID        string   `yaml:"group_id"`
	SchemaRegistry string   `yaml:"schema_registry"`
	Topics         []string `yaml:"topics"`
}

type SMTP struct {
	Host string `yaml:"host"`
	Port int    `yaml:"port"`
	From string `yaml:"from"`
}

type SMS struct {
	BaseURL   string `yaml:"base_url"`
	SenderID  string `yaml:"sender_id"`
	APIKeyEnv string `yaml:"api_key_env"`
}

type CustomerService struct {
	BaseURL   string `yaml:"base_url"`
	TimeoutMs int    `yaml:"timeout_ms"`
}

type Config struct {
	Kafka           Kafka           `yaml:"kafka"`
	SMTP            SMTP            `yaml:"smtp"`
	SMS             SMS             `yaml:"sms"`
	CustomerService CustomerService `yaml:"customer_service"`
	MetricsAddr     string          `yaml:"metrics_addr"`
}

// Load reads application.yml and then application-<env>.yml on top of it, if env is set.
func Load(dir, env string) (*Config, error) {
	cfg := &Config{}
	if err := merge(filepath.Join(dir, "application.yml"), cfg); err != nil {
		return nil, err
	}
	if env != "" {
		if err := merge(filepath.Join(dir, fmt.Sprintf("application-%s.yml", env)), cfg); err != nil {
			return nil, err
		}
	}
	if len(cfg.Kafka.Topics) == 0 {
		return nil, fmt.Errorf("no kafka topics configured")
	}
	return cfg, nil
}

func merge(path string, cfg *Config) error {
	data, err := os.ReadFile(path)
	if err != nil {
		return fmt.Errorf("read %s: %w", path, err)
	}
	if err := yaml.Unmarshal(data, cfg); err != nil {
		return fmt.Errorf("parse %s: %w", path, err)
	}
	return nil
}
