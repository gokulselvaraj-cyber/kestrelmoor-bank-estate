package events

import (
	"encoding/binary"
	"encoding/json"
	"fmt"
	"net/http"
	"sync"
	"time"

	"github.com/linkedin/goavro/v2"
)

// Decoder reads Confluent wire-format Avro: magic byte 0, 4-byte schema id, then the Avro body.
type Decoder struct {
	registry string
	http     *http.Client
	mu       sync.Mutex
	codecs   map[uint32]*goavro.Codec
}

func NewDecoder(registry string) *Decoder {
	return &Decoder{registry: registry, http: &http.Client{Timeout: 5 * time.Second}, codecs: map[uint32]*goavro.Codec{}}
}

func (d *Decoder) decode(value []byte) (map[string]any, error) {
	if len(value) < 5 || value[0] != 0 {
		return nil, fmt.Errorf("not confluent avro")
	}
	codec, err := d.codec(binary.BigEndian.Uint32(value[1:5]))
	if err != nil {
		return nil, err
	}
	native, _, err := codec.NativeFromBinary(value[5:])
	if err != nil {
		return nil, err
	}
	m, ok := native.(map[string]any)
	if !ok {
		return nil, fmt.Errorf("unexpected avro type %T", native)
	}
	return m, nil
}

func (d *Decoder) codec(id uint32) (*goavro.Codec, error) {
	d.mu.Lock()
	defer d.mu.Unlock()
	if c, ok := d.codecs[id]; ok {
		return c, nil
	}
	resp, err := d.http.Get(fmt.Sprintf("%s/schemas/ids/%d", d.registry, id))
	if err != nil {
		return nil, err
	}
	defer resp.Body.Close()
	var body struct {
		Schema string `json:"schema"`
	}
	if err := json.NewDecoder(resp.Body).Decode(&body); err != nil {
		return nil, err
	}
	c, err := goavro.NewCodec(body.Schema)
	if err != nil {
		return nil, err
	}
	d.codecs[id] = c
	return c, nil
}

func (d *Decoder) AccountOpened(value []byte) (AccountOpened, error) {
	m, err := d.decode(value)
	if err != nil {
		return AccountOpened{}, err
	}
	return AccountOpened{
		AccountID:   str(m["accountId"]),
		PartyID:     str(m["partyId"]),
		ProductCode: str(m["productCode"]),
		SortCode:    str(m["sortCode"]),
		OpenedAt:    num(m["openedAt"]),
	}, nil
}

func (d *Decoder) PaymentSettled(value []byte) (PaymentSettled, error) {
	m, err := d.decode(value)
	if err != nil {
		return PaymentSettled{}, err
	}
	return PaymentSettled{
		PaymentID:   str(m["paymentId"]),
		AccountID:   str(m["accountId"]),
		PartyID:     str(m["partyId"]),
		AmountMinor: num(m["amountMinor"]),
		Currency:    str(m["currency"]),
		Reference:   str(m["reference"]),
		SettledAt:   num(m["settledAt"]),
	}, nil
}

func (d *Decoder) PaymentFailed(value []byte) (PaymentFailed, error) {
	m, err := d.decode(value)
	if err != nil {
		return PaymentFailed{}, err
	}
	return PaymentFailed{
		PaymentID:  str(m["paymentId"]),
		AccountID:  str(m["accountId"]),
		PartyID:    str(m["partyId"]),
		ReasonCode: str(m["reasonCode"]),
	}, nil
}

func str(v any) string {
	s, _ := v.(string)
	return s
}

func num(v any) int64 {
	switch n := v.(type) {
	case int64:
		return n
	case int32:
		return int64(n)
	}
	return 0
}
