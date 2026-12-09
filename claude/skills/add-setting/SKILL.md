---
name: add-setting
description: Adds an application setting to a service built from aur.archetypes.api. Creates an options record bound strictly, a validator with production rules, values in all four appsettings files with secrets as placeholders, and wires it where it is used. Use when the service needs a new configurable value or section.
argument-hint: <Section> [keys with types and defaults], e.g. Billing InvoicePrefix:string DueDays:int=30
---

# Add a setting

Settings are bound once at startup into `AppSettings`, strictly (an unknown key is an error) and validated (the app exits with 78 when invalid). They are passed as parameters to the methods that need them, never injected as `AppSettings`. The service's own guide is `docs/guides/app-settings.md`.

## Ask only what is missing

- **Keys:** each with its type, and a default when one makes sense.
- **Per environment:** which keys differ by environment, and which are secrets.
- **Production:** what production must refuse (a local host, a disabled encryption, a short key).

## Conventions

- **Time** is in seconds and the name says so (`TimeoutSeconds`). Switches are `Enabled`; sizes carry the unit (`MaxSizeBytes`).
- **Grouping:** one level when the keys belong together (a section); otherwise a flat property.
- **Defaults:** a key with a sensible default has it in the record and may be left out of the files.

## Files

The root namespace is `RootNamespace` in `src/Core/Core.csproj`, without `.Core`.

### 1. Record: `src/Core/Settings/<Section>Options.cs`

```csharp
namespace <Root>.Core.Settings;

public sealed record BillingOptions
{
    public required string InvoicePrefix { get; init; }

    public int DueDays { get; init; } = 30;
}
```

### 2. Property in `src/Core/Settings/AppSettings.cs`

Use `required` when the section must be in the files; `= new()` when every key has a default.

### 3. Validator: `src/Core/Validators/<Section>OptionsValidator.cs`

```csharp
public sealed class BillingOptionsValidator : AbstractValidator<BillingOptions>
{
    public BillingOptionsValidator(bool isProduction)
    {
        RuleFor(x => x.InvoicePrefix).NotEmpty();
        RuleFor(x => x.DueDays).GreaterThan(0);

        When(_ => isProduction, () =>
        {
            // What production must refuse.
        });
    }
}
```

Drop the `isProduction` parameter and the `When` when nothing differs in production. Wire it in `AppSettingsValidator`:

```csharp
RuleFor(x => x.Billing).NotNull().SetValidator(new BillingOptionsValidator(isProduction));
```

### 4. Values in the four files

- **`appsettings.json`:** the section, with what is the same everywhere; what differs, or is secret, empty.
- **`appsettings.Development.json`:** the local values. Devsbx values are fine here.
- **`appsettings.Staging.json` and `appsettings.Production.json`:** the deployed values. A secret is `{{NAME}}`, the environment variable that supplies it (`{{BILLING_API_TOKEN}}` for `Billing__ApiToken`).

### 5. Use it

- **In code:** pass `appSettings.<Section>` as a parameter to the `Add…` method that needs it (`Program.cs`, `AddAppInfra`).
- **In a feature or client:** register the record (`services.AddSingleton(appSettings.Billing)`) in `AddAppInfra` and take `BillingOptions` in the constructor.
- **In the features fixture:** when a feature uses it and `tests/Tests.Integration/Support/FeaturesFixture.cs` exists, register it there with test values.

### 6. Tests

- **`tests/Tests/Core/Validators/<Section>OptionsValidatorTests.cs`:**
  - One case per rule: valid, and each failure.
  - For a production rule, that production refuses what development accepts.
  - Use `TheoryData` for sets of cases.
- **`AppSettingsFileTests` already covers the files.** It loads the real ones strictly and validates Development. Add a case there only when production must refuse a development value of this section, the way `ProductionRefusesTheDevelopmentApiKey` does.

## Verify

1. `dotnet build <solution>` and `dotnet format <solution> --verify-no-changes`.
2. `make test-unit`, or `make wsl-test-unit` on Windows.
3. Report:
   - The keys.
   - Where each value comes from per environment.
   - The environment variables a deployment must supply.
