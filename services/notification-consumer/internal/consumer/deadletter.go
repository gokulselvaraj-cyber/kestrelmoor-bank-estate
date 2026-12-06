package consumer

import (
	"context"
	"encoding/json"
	"time"

	"github.com/segmentio/kafka-go"
)

// DeadLetter writes messages that still fail after retries to notifications.dlq, with the reason,
// so the digital support team can replay them.
type DeadLetter struct {
	writer *kafka.Writer
}

func NewDeadLetter(brokers []string) *DeadLetter {
	return &DeadLetter{writer: &kafka.Writer{
		Addr:         kafka.TCP(brokers...),
		Topic:        "notifications.dlq",
		Balancer:     &kafka.Hash{},
		RequiredAcks: kafka.RequireAll,
		BatchTimeout: 50 * time.Millisecond,
	}}
}

type deadLetterRecord struct {
	SourceTopic string    `json:"sourceTopic"`
	Reason      string    `json:"reason"`
	FailedAt    time.Time `json:"failedAt"`
	Payload     []byte    `json:"payload"`
}

func (d *DeadLetter) Send(ctx context.Context, topic string, value []byte, reason error) error {
	body, err := json.Marshal(deadLetterRecord{SourceTopic: topic, Reason: reason.Error(),
		FailedAt: time.Now().UTC(), Payload: value})
	if err != nil {
		return err
	}
	return d.writer.WriteMessages(ctx, kafka.Message{Key: []byte(topic), Value: body})
}

func (d *DeadLetter) Close() error {
	return d.writer.Close()
}
