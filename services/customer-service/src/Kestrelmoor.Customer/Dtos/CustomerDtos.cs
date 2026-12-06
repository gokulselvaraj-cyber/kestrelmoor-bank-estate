using Kestrelmoor.Customer.Domain;

namespace Kestrelmoor.Customer.Dtos;

public record CreateCustomerRequest(
    string Title,
    string FirstName,
    string LastName,
    DateOnly DateOfBirth,
    string NationalInsuranceNumber,
    string Email,
    string MobilePhone,
    string Postcode,
    string BuildingNumber);

public record CustomerResponse(
    string CustomerId,
    string FullName,
    DateOnly DateOfBirth,
    string Email,
    string MobilePhone,
    AddressResponse? Address,
    KycStatus KycStatus,
    bool UnderLegalHold);

public record AddressResponse(string Line1, string? Line2, string Town, string Postcode, string Country);

public record KycResponse(string CustomerId, string Status, DateTimeOffset? CheckedAt);

public record PlaceHoldRequest(HoldReason Reason, string CaseRef);

public record ComplaintSummaryResponse(string ComplaintId, string Summary, DateOnly FinalResponseDue);
