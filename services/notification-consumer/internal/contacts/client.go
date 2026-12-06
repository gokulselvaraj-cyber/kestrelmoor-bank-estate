package contacts

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"strings"
	"time"
)

type Contact struct {
	CustomerID  string `json:"customerId"`
	FullName    string `json:"fullName"`
	FirstName   string `json:"-"`
	Email       string `json:"email"`
	MobilePhone string `json:"mobilePhone"`
}

// Client reads contact details from customer-service.
type Client struct {
	baseURL string
	http    *http.Client
}

func NewClient(baseURL string, timeoutMs int) *Client {
	return &Client{baseURL: strings.TrimRight(baseURL, "/"),
		http: &http.Client{Timeout: time.Duration(timeoutMs) * time.Millisecond}}
}

func (c *Client) Lookup(ctx context.Context, customerID string) (Contact, error) {
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, c.baseURL+"/v1/customers/"+customerID, nil)
	if err != nil {
		return Contact{}, err
	}
	resp, err := c.http.Do(req)
	if err != nil {
		return Contact{}, err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return Contact{}, fmt.Errorf("customer-service returned %d for %s", resp.StatusCode, customerID)
	}
	var contact Contact
	if err := json.NewDecoder(resp.Body).Decode(&contact); err != nil {
		return Contact{}, err
	}
	contact.FirstName = strings.Fields(contact.FullName + " ")[0]
	return contact, nil
}
