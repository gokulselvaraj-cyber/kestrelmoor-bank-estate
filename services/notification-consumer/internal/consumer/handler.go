package consumer

import (
	"context"
	"fmt"

	"kestrelmoor.internal/notification-consumer/internal/contacts"
	"kestrelmoor.internal/notification-consumer/internal/events"
	"kestrelmoor.internal/notification-consumer/internal/notify"
)

type Handler struct {
	decoder   *events.Decoder
	directory *contacts.Client
	email     *notify.EmailSender
	sms       *notify.SMSSender
	templates *notify.Templates
}

func NewHandler(d *events.Decoder, c *contacts.Client, e *notify.EmailSender, s *notify.SMSSender,
	t *notify.Templates) *Handler {
	return &Handler{decoder: d, directory: c, email: e, sms: s, templates: t}
}

func (h *Handler) Handle(ctx context.Context, topic string, value []byte) error {
	switch topic {
	case "accounts.opened":
		ev, err := h.decoder.AccountOpened(value)
		if err != nil {
			return err
		}
		return h.welcome(ctx, ev)
	case "payments.settled":
		ev, err := h.decoder.PaymentSettled(value)
		if err != nil {
			return err
		}
		return h.paymentSent(ctx, ev)
	case "payments.failed":
		ev, err := h.decoder.PaymentFailed(value)
		if err != nil {
			return err
		}
		return h.paymentFailed(ctx, ev)
	default:
		return fmt.Errorf("no handler for topic %q", topic)
	}
}

func (h *Handler) welcome(ctx context.Context, ev events.AccountOpened) error {
	c, err := h.directory.Lookup(ctx, ev.PartyID)
	if err != nil {
		return err
	}
	body, err := h.templates.Render("welcome-email", map[string]any{
		"firstName":   c.FirstName,
		"productName": productName(ev.ProductCode),
		"sortCode":    ev.SortCode,
	})
	if err != nil {
		return err
	}
	return h.email.Send(ctx, c.Email, "Welcome to Kestrelmoor Bank", body)
}

func (h *Handler) paymentSent(ctx context.Context, ev events.PaymentSettled) error {
	c, err := h.directory.Lookup(ctx, ev.PartyID)
	if err != nil {
		return err
	}
	body, err := h.templates.Render("payment-sent-sms", map[string]any{
		"amount":    formatMinor(ev.AmountMinor, ev.Currency),
		"reference": ev.Reference,
	})
	if err != nil {
		return err
	}
	return h.sms.Send(ctx, c.MobilePhone, body)
}

func (h *Handler) paymentFailed(ctx context.Context, ev events.PaymentFailed) error {
	c, err := h.directory.Lookup(ctx, ev.PartyID)
	if err != nil {
		return err
	}
	body, err := h.templates.Render("payment-failed-sms", map[string]any{"reason": friendlyReason(ev.ReasonCode)})
	if err != nil {
		return err
	}
	return h.sms.Send(ctx, c.MobilePhone, body)
}

func productName(code string) string {
	names := map[string]string{
		"CUR": "Current Account", "CPL": "Current Plus", "STU": "Student Account", "SAV": "Easy Saver",
		"ISA": "Cash ISA", "FIX": "Fixed Saver", "BUS": "Business Current", "JNR": "Junior Saver",
	}
	if n, ok := names[code]; ok {
		return n
	}
	return "account"
}

func friendlyReason(code string) string {
	switch code {
	case "DAILY_LIMIT", "SINGLE_LIMIT":
		return "it is over your payment limit"
	case "ACCOUNT_NOT_TRANSACTABLE":
		return "your account cannot make payments at the moment"
	default:
		return "the receiving bank did not accept it"
	}
}

func formatMinor(minor int64, currency string) string {
	symbol := map[string]string{"GBP": "£", "EUR": "€", "USD": "$"}[currency]
	return fmt.Sprintf("%s%d.%02d", symbol, minor/100, minor%100)
}
