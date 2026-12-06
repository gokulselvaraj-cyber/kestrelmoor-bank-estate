using Kestrelmoor.Customer.Domain;
using Microsoft.EntityFrameworkCore;

namespace Kestrelmoor.Customer.Data;

public partial class CustomerDbContextExtras
{
    public static void Configure(ModelBuilder b)
    {
        b.Entity<Consent>(e =>
        {
            e.ToTable("consent");
            e.HasKey(c => c.ConsentId);
            e.Property(c => c.ConsentId).HasColumnName("consent_id");
            e.Property(c => c.CustomerId).HasColumnName("customer_id").HasMaxLength(12);
            e.Property(c => c.Channel).HasColumnName("channel").HasConversion<string>().HasMaxLength(8);
            e.Property(c => c.Granted).HasColumnName("granted");
            e.Property(c => c.Source).HasColumnName("source").HasMaxLength(20);
            e.Property(c => c.RecordedAt).HasColumnName("recorded_at");
        });

        b.Entity<AuditEvent>(e =>
        {
            e.ToTable("audit_event");
            e.HasKey(a => a.AuditEventId);
            e.Property(a => a.AuditEventId).HasColumnName("audit_event_id");
            e.Property(a => a.CustomerId).HasColumnName("customer_id").HasMaxLength(12);
            e.Property(a => a.Action).HasColumnName("action").HasMaxLength(40);
            e.Property(a => a.Actor).HasColumnName("actor").HasMaxLength(60);
            e.Property(a => a.Detail).HasColumnName("detail").HasMaxLength(400);
            e.Property(a => a.At).HasColumnName("at");
        });
    }
}
