package notify

import (
	"context"
	"fmt"
	"net/smtp"
	"strings"
)

type EmailSender struct {
	addr string
	from string
}

func NewEmailSender(host string, port int, from string) *EmailSender {
	return &EmailSender{addr: fmt.Sprintf("%s:%d", host, port), from: from}
}

func (s *EmailSender) Send(_ context.Context, to, subject, htmlBody string) error {
	if to == "" {
		return fmt.Errorf("no email address")
	}
	msg := buildMessage(s.from, to, subject, htmlBody)
	return smtp.SendMail(s.addr, nil, extractAddress(s.from), []string{to}, []byte(msg))
}

func buildMessage(from, to, subject, body string) string {
	var b strings.Builder
	b.WriteString("From: " + from + "\r\n")
	b.WriteString("To: " + to + "\r\n")
	b.WriteString("Subject: " + subject + "\r\n")
	b.WriteString("MIME-Version: 1.0\r\n")
	b.WriteString("Content-Type: text/html; charset=UTF-8\r\n\r\n")
	b.WriteString(body)
	return b.String()
}

func extractAddress(from string) string {
	if i := strings.Index(from, "<"); i >= 0 {
		return strings.TrimSuffix(from[i+1:], ">")
	}
	return from
}
