FROM mcr.microsoft.com/dotnet/sdk:8.0 AS build
WORKDIR /src
COPY src/Kestrelmoor.Customer/Kestrelmoor.Customer.csproj Kestrelmoor.Customer/
RUN dotnet restore Kestrelmoor.Customer/Kestrelmoor.Customer.csproj
COPY src/Kestrelmoor.Customer/ Kestrelmoor.Customer/
RUN dotnet publish Kestrelmoor.Customer/Kestrelmoor.Customer.csproj -c Release -o /app --no-restore

FROM mcr.microsoft.com/dotnet/aspnet:8.0
WORKDIR /app
COPY --from=build /app .
USER app
EXPOSE 8080
ENTRYPOINT ["dotnet", "Kestrelmoor.Customer.dll"]
