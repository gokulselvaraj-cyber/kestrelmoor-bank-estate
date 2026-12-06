package contacts

import (
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"strings"
)

type consent struct {
	Channel string `json:"channel"`
	Granted bool   `json:"granted"`
}

// MarketingAllowed reports whether the customer agreed to marketing on a channel (EMAIL, SMS, POST, PHONE).
// Service messages such as payment confirmations do not need this; only marketing templates check it.
func (c *Client) MarketingAllowed(ctx context.Context, customerID, channel string) (bool, error) {
	req, err := http.NewRequestWithContext(ctx, http.MethodGet,
		c.baseURL+"/v1/customers/"+customerID+"/consents", nil)
	if err != nil {
		return false, err
	}
	resp, err := c.http.Do(req)
	if err != nil {
		return false, err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return false, fmt.Errorf("consents returned %d", resp.StatusCode)
	}
	var list []consent
	if err := json.NewDecoder(resp.Body).Decode(&list); err != nil {
		return false, err
	}
	for _, c := range list {
		if strings.EqualFold(c.Channel, channel) {
			return c.Granted, nil
		}
	}
	return false, nil
}
