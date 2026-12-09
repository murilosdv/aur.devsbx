---
name: add-error
description: Adds an expected failure (an ApplicationError with a stable code) to AppErrors in a service built from aur.archetypes.api, and, when the rule reads the database, the FeatureValidator that returns it. Use when a feature needs a not found, a conflict, a forbidden or another expected failure.
argument-hint: <Area> <Kind> <reason> "<message>", e.g. Orders Conflict reference_taken "That reference belongs to another order."
---

# Add an error

Expected failures are values, not exceptions: a feature returns an `ApplicationError` and the endpoint's `ToHttpResult()` turns it into a problem+json answer with the matching status.

## Where

`src/Core/Errors/AppErrors.cs`: one nested static class per area, one `static readonly` field per error, alphabetical within the class. The root namespace is `RootNamespace` in `src/Core/Core.csproj`, without `.Core`.

```csharp
public static class Orders
{
    public static readonly ApplicationError NotFound =
        ApplicationError.NotFound("order.not_found", "There is no such order.");

    public static readonly ApplicationError ReferenceTaken =
        ApplicationError.Conflict("order.reference_taken", "That reference belongs to another order.");
}
```

| Kind | Status | For |
|---|---|---|
| `Validation` | 400 | A rule about the input that needs more than its shape. |
| `Unauthorized` | 401 | Rare: authentication is the pipeline's job. |
| `Forbidden` | 403 | The caller is known but may not do this to this resource (not the owner). |
| `NotFound` | 404 | The resource does not exist, or the caller may not know it exists. |
| `Conflict` | 409 | The state forbids it: already done, taken, wrong status. |
| `Failure` | 500 | Expected but unrecoverable. |
| `Unavailable` | 503 | A dependency is down. |

- **Code:** `<area singular>.<reason in snake_case>`. It is stable: clients rely on it, so never change it once released.
- **Message:** one sentence for the client. It can say what to do next, never internals.
- **The foundation's errors:** `StandardErrors` already has the generic ones. Do not repeat them.

## A rule that reads the database

A rule that reads the database is a `FeatureValidator` of the request, in the feature's file, so `ExecuteAsync` only ever sees valid requests. The validator gets services through its constructor.

```csharp
internal sealed class CreateOrderReferenceValidator : FeatureValidator<CreateOrderRequest>
{
    public CreateOrderReferenceValidator(AppDbContext db)
    {
        RuleFor(x => x.Reference)
            .MustAsync(async (reference, cancellationToken) => await db.Orders.AnyAsync(x => x.Reference == reference, cancellationToken) is false)
            .WithMessage(AppErrors.Orders.ReferenceTaken.Message);
    }

    public override ApplicationError? Error => AppErrors.Orders.ReferenceTaken;
}
```

- **A unique value that can race:** use the index and the unique violation map instead (`/aur:add-entity`, step 5). A validator checking first does not stop two inserts arriving together.
- **A state found while executing** (the order is already paid): the feature returns the error from `ExecuteAsync` (`return AppErrors.Orders.AlreadyPaid;`).

## Verify

1. `dotnet build <solution>` and `dotnet format <solution> --verify-no-changes`.
2. Report the code, the status, and where the feature returns it. The test that proves it is the feature test (`/aur:add-tests`).
