package notify

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"time"
)

// SMSSender posts to the PingPost SMS API.
type SMSSender struct {
	baseURL  string
	senderID string
	apiKey   string
	http     *http.Client
}

func NewSMSSender(baseURL, senderID, apiKey string) *SMSSender {
	return &SMSSender{baseURL: baseURL, senderID: senderID, apiKey: apiKey, http: &http.Client{Timeout: 5 * time.Second}}
}

func (s *SMSSender) Send(ctx context.Context, to, text string) error {
	if to == "" {
		return fmt.Errorf("no mobile number")
	}
	payload, _ := json.Marshal(map[string]string{"from": s.senderID, "to": to, "text": text})
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, s.baseURL+"/sms", bytes.NewReader(payload))
	if err != nil {
		return err
	}
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("Authorization", "Bearer "+s.apiKey)
	resp, err := s.http.Do(req)
	if err != nil {
		return err
	}
	defer resp.Body.Close()
	if resp.StatusCode >= 300 {
		return fmt.Errorf("pingpost returned %d", resp.StatusCode)
	}
	return nil
}
