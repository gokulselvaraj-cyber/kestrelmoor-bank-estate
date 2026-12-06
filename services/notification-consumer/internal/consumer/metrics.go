package consumer

import (
	"github.com/prometheus/client_golang/prometheus"
	"github.com/prometheus/client_golang/prometheus/promauto"
)

var (
	handled = promauto.NewCounterVec(prometheus.CounterOpts{
		Name: "notifications_handled_total",
		Help: "Messages handled by topic and result.",
	}, []string{"topic", "result"})

	latency = promauto.NewHistogramVec(prometheus.HistogramOpts{
		Name:    "notification_handle_seconds",
		Help:    "Time to handle one message.",
		Buckets: prometheus.DefBuckets,
	}, []string{"topic"})
)
