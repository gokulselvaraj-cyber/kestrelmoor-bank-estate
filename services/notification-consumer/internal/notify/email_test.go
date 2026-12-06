package notify

import (
	"strings"
	"testing"
)

func TestExtractAddress(t *testing.T) {
	if got := extractAddress("Kestrelmoor Bank <no-reply@kestrelmoor.example>"); got != "no-reply@kestrelmoor.example" {
		t.Fatalf("got %q", got)
	}
}

func TestBuildMessageHasHeaders(t *testing.T) {
	msg := buildMessage("a@x.example", "b@y.example", "Hi", "<p>x</p>")
	for _, h := range []string{"From: a@x.example", "To: b@y.example", "Subject: Hi", "Content-Type: text/html"} {
		if !strings.Contains(msg, h) {
			t.Errorf("missing %q", h)
		}
	}
}
