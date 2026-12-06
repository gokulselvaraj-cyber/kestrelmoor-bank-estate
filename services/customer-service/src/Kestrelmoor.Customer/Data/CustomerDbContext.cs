using Kestrelmoor.Customer.Domain;
using Microsoft.EntityFrameworkCore;

namespace Kestrelmoor.Customer.Data;

public class CustomerDbContext : DbContext
{
    public CustomerDbContext(DbContextOptions<CustomerDbContext> options) : base(options)
    {
    }

    public DbSet<Domain.Customer> Customers => Set<Domain.Customer>();

    public DbSet<Address> Addresses => Set<Address>();

    public DbSet<Hold> Holds => Set<Hold>();

    public DbSet<Complaint> Complaints => Set<Complaint>();

    public DbSet<KycCheck> KycChecks => Set<KycCheck>();

    protected override void OnModelCreating(ModelBuilder b)
    {
        b.HasDefaultSchema("customer");

        b.Entity<Domain.Customer>(e =>
        {
            e.ToTable("customer");
            e.HasKey(c => c.CustomerId);
            e.Property(c => c.CustomerId).HasColumnName("customer_id").HasMaxLength(12);
            e.Property(c => c.Title).HasColumnName("title").HasMaxLength(10);
            e.Property(c => c.FirstName).HasColumnName("first_name").HasMaxLength(60);
            e.Property(c => c.LastName).HasColumnName("last_name").HasMaxLength(60);
            e.Property(c => c.DateOfBirth).HasColumnName("date_of_birth");
            e.Property(c => c.NationalInsuranceNumber).HasColumnName("ni_number").HasMaxLength(13);
            e.Property(c => c.Email).HasColumnName("email").HasMaxLength(120);
            e.Property(c => c.MobilePhone).HasColumnName("mobile_phone").HasMaxLength(20);
            e.Property(c => c.KycStatus).HasColumnName("kyc_status").HasConversion<string>().HasMaxLength(12);
            e.Property(c => c.KycCheckedAt).HasColumnName("kyc_checked_at");
            e.Property(c => c.CreatedAt).HasColumnName("created_at");
            e.Property(c => c.ClosedAt).HasColumnName("closed_at");
            e.Ignore(c => c.FullName);
            e.Ignore(c => c.CurrentAddress);
            e.HasMany(c => c.Addresses).WithOne().HasForeignKey(a => a.CustomerId);
            e.HasMany(c => c.Holds).WithOne().HasForeignKey(h => h.CustomerId);
        });

        b.Entity<Address>(e =>
        {
            e.ToTable("address");
            e.HasKey(a => a.AddressId);
            e.Property(a => a.AddressId).HasColumnName("address_id");
            e.Property(a => a.CustomerId).HasColumnName("customer_id");
            e.Property(a => a.Line1).HasColumnName("line1").HasMaxLength(100);
            e.Property(a => a.Line2).HasColumnName("line2").HasMaxLength(100);
            e.Property(a => a.Town).HasColumnName("town").HasMaxLength(60);
            e.Property(a => a.Postcode).HasColumnName("postcode").HasMaxLength(10);
            e.Property(a => a.Country).HasColumnName("country").HasMaxLength(2);
            e.Property(a => a.ValidFrom).HasColumnName("valid_from");
            e.Property(a => a.ValidTo).HasColumnName("valid_to");
        });

        b.Entity<Hold>(e =>
        {
            e.ToTable("legal_hold");
            e.HasKey(h => h.HoldId);
            e.Property(h => h.HoldId).HasColumnName("hold_id");
            e.Property(h => h.CustomerId).HasColumnName("customer_id");
            e.Property(h => h.Reason).HasColumnName("reason").HasConversion<string>().HasMaxLength(20);
            e.Property(h => h.CaseRef).HasColumnName("case_ref").HasMaxLength(30);
            e.Property(h => h.PlacedBy).HasColumnName("placed_by").HasMaxLength(60);
            e.Property(h => h.PlacedAt).HasColumnName("placed_at");
            e.Property(h => h.LiftedAt).HasColumnName("lifted_at");
            e.Ignore(h => h.IsActive);
        });

        b.Entity<Complaint>(e =>
        {
            e.ToTable("complaint");
            e.HasKey(c => c.ComplaintId);
            e.Property(c => c.ComplaintId).HasColumnName("complaint_id").HasMaxLength(14);
            e.Property(c => c.CustomerId).HasColumnName("customer_id");
            e.Property(c => c.Channel).HasColumnName("channel").HasMaxLength(10);
            e.Property(c => c.Category).HasColumnName("category").HasMaxLength(30);
            e.Property(c => c.Text).HasColumnName("text");
            e.Property(c => c.Summary).HasColumnName("summary");
            e.Property(c => c.ReceivedAt).HasColumnName("received_at");
            e.Property(c => c.SummarisedAt).HasColumnName("summarised_at");
            e.Ignore(c => c.FinalResponseDue);
        });

        b.Entity<KycCheck>(e =>
        {
            e.ToTable("kyc_check");
            e.HasKey(k => k.KycCheckId);
            e.Property(k => k.KycCheckId).HasColumnName("kyc_check_id");
            e.Property(k => k.CustomerId).HasColumnName("customer_id");
            e.Property(k => k.Outcome).HasColumnName("outcome").HasConversion<string>().HasMaxLength(12);
            e.Property(k => k.Reasons).HasColumnName("reasons").HasMaxLength(400);
            e.Property(k => k.CheckedAt).HasColumnName("checked_at");
        });

        CustomerDbContextExtras.Configure(b);
    }
}
