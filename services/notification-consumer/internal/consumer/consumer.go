package consumer

import (
	"context"
	"errors"
	"log/slog"
	"time"

	"github.com/segmentio/kafka-go"

	"kestrelmoor.internal/notification-consumer/internal/config"
)

// Run reads every configured topic with one consumer group and hands each message to the handler.
// A message is retried 3 times; if it still fails it goes to notifications.dlq and is committed.
func Run(ctx context.Context, cfg config.Kafka, h *Handler, dlq *DeadLetter) error {
	reader := kafka.NewReader(kafka.ReaderConfig{
		Brokers:        cfg.Brokers,
		GroupID:        cfg.GroupID,
		GroupTopics:    cfg.Topics,
		MinBytes:       1,
		MaxBytes:       1 << 20,
		CommitInterval: time.Second,
		StartOffset:    kafka.LastOffset,
	})
	defer reader.Close()

	for {
		msg, err := reader.FetchMessage(ctx)
		if err != nil {
			if errors.Is(err, context.Canceled) {
				return nil
			}
			return err
		}
		start := time.Now()
		err = retry(ctx, 3, 500*time.Millisecond, func() error { return h.Handle(ctx, msg.Topic, msg.Value) })
		if err != nil {
			handled.WithLabelValues(msg.Topic, "error").Inc()
			slog.Warn("notification failed, sending to DLQ", "topic", msg.Topic, "offset", msg.Offset, "err", err)
			if dlqErr := dlq.Send(ctx, msg.Topic, msg.Value, err); dlqErr != nil {
				slog.Error("dead letter write failed", "err", dlqErr)
			}
		} else {
			handled.WithLabelValues(msg.Topic, "ok").Inc()
		}
		latency.WithLabelValues(msg.Topic).Observe(time.Since(start).Seconds())
		if err := reader.CommitMessages(ctx, msg); err != nil {
			slog.Error("commit failed", "topic", msg.Topic, "err", err)
		}
	}
}
