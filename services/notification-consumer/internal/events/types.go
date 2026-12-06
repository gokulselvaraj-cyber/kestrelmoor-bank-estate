package events

type AccountOpened struct {
	AccountID   string
	PartyID     string
	ProductCode string
	SortCode    string
	OpenedAt    int64
}

type PaymentSettled struct {
	PaymentID   string
	AccountID   string
	PartyID     string
	AmountMinor int64
	Currency    string
	Reference   string
	SettledAt   int64
}

type PaymentFailed struct {
	PaymentID  string
	AccountID  string
	PartyID    string
	ReasonCode string
}
