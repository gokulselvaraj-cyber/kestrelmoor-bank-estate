using Kestrelmoor.Customer.Data;
using Kestrelmoor.Customer.Options;
using Kestrelmoor.Customer.Services;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.EntityFrameworkCore;
using Prometheus;

var builder = WebApplication.CreateBuilder(args);

builder.Services.AddDbContext<CustomerDbContext>(o =>
    o.UseNpgsql(builder.Configuration.GetConnectionString("Customer")));

builder.Services.Configure<AddressLookupOptions>(builder.Configuration.GetSection("AddressLookup"));
builder.Services.Configure<AiGatewayOptions>(builder.Configuration.GetSection("AiGateway"));
builder.Services.Configure<KycOptions>(builder.Configuration.GetSection("Kyc"));
builder.Services.Configure<RetentionOptions>(builder.Configuration.GetSection("Retention"));

builder.Services.AddHttpClient<AddressLookupClient>().AddStandardResilienceHandler();
builder.Services.AddHttpClient<AiGatewayClient>().AddStandardResilienceHandler();

builder.Services.AddScoped<CustomerService>();
builder.Services.AddScoped<KycService>();
builder.Services.AddScoped<LegalHoldService>();
builder.Services.AddScoped<ComplaintSummaryService>();
builder.Services.AddHttpContextAccessor();
builder.Services.AddScoped<AuditTrail>();
builder.Services.AddScoped<ConsentService>();
builder.Services.AddScoped<ComplaintService>();
builder.Services.AddScoped<CustomerSearchService>();
builder.Services.AddScoped<AddressChangeService>();
builder.Services.AddHostedService<RetentionPurgeWorker>();

builder.Services
    .AddAuthentication(JwtBearerDefaults.AuthenticationScheme)
    .AddJwtBearer(o =>
    {
        o.Authority = builder.Configuration["Auth:Authority"];
        o.Audience = builder.Configuration["Auth:Audience"];
    });
builder.Services.AddAuthorization(o =>
{
    o.AddPolicy("customers.read", p => p.RequireClaim("scope", "customers.read"));
    o.AddPolicy("customers.write", p => p.RequireClaim("scope", "customers.write"));
    o.AddPolicy("complaints.write", p => p.RequireClaim("scope", "complaints.write"));
    o.AddPolicy("staff.search", p => p.RequireClaim("scope", "staff.search"));
});

builder.Services.AddControllers();
builder.Services.AddHealthChecks().AddDbContextCheck<CustomerDbContext>();

var app = builder.Build();

app.UseAuthentication();
app.UseAuthorization();
app.UseHttpMetrics();
app.MapControllers();
app.MapHealthChecks("/health");
app.MapMetrics();

app.Run();
