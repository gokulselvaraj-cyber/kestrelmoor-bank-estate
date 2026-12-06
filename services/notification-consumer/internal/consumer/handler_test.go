package consumer

import "testing"

func TestFormatMinor(t *testing.T) {
	cases := map[int64]string{12345: "£123.45", 5: "£0.05", 100000: "£1000.00"}
	for in, want := range cases {
		if got := formatMinor(in, "GBP"); got != want {
			t.Errorf("formatMinor(%d) = %q, want %q", in, got, want)
		}
	}
}

func TestProductNameFallsBack(t *testing.T) {
	if got := productName("XYZ"); got != "account" {
		t.Errorf("got %q", got)
	}
}
