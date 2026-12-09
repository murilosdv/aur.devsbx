---
name: add-entity
description: Adds a database entity to a service built from aur.archetypes.api. Creates the entity class, its limits, its EF configuration (lengths, indexes, relationships), the DbSet, and the conflict error of a unique index clients can collide with. Use when the model needs a new table.
argument-hint: <Entity> [fields], e.g. Order reference:string(64,unique) total:decimal status:enum
---

# Add an entity

## Names

- **Root namespace:** `RootNamespace` in `src/Core/Core.csproj`, without `.Core`.
- **Entity:** singular PascalCase (`Order`). The table is its plural in snake case (`orders`), in the `app` schema; `EntityConfigurationBase` does that.

## Ask only what is missing

- **Fields:** each with its type, whether it is required, and its length for text.
- **Soft delete:** whether rows are soft deleted (`SoftDeletableEntity`) or removed (`Entity`).
- **Unique values:** which ones are unique, and whether a client can collide with them (a handle, a reference typed by a person). Those need a conflict error.
- **Relationships:** to which entity, and what happens on delete. Default to `Restrict`.

## Files

### 1. Limits: `src/Core/Constants/<Area>Rules.cs`

Lengths used by both the column and the validators are constants, built from the foundation's `FieldLengths`: `Tiny` 16, `Small` 32, `Medium` 64, `Large` 128, `XLarge` 256, `XXLarge` 512, `Text` 2048, `LongText` 32768. Add to the file when it exists.

```csharp
using Aurore.Foundation.Core.Constants;

namespace <Root>.Core.Constants;

public static class OrderRules
{
    public const int ReferenceMaxLength = FieldLengths.Medium;
    public const int StatusMaxLength = FieldLengths.Tiny;
}
```

### 2. Entity: `src/Core/Domain/Entities/<Entity>.cs`

`Entity` gives `Id` (a version 7 Guid made by the application), `CreatedAt` and `UpdatedAt`, filled by the interceptors. `SoftDeletableEntity` adds the soft delete, and the query filter hides deleted rows. An enum goes in its own file next to it.

- **Properties:** `required` for what must be set at creation; `init` for what never changes after it, `set` for what does.
- **Navigations:** `= null!` for a single one, `= []` for a collection.

```csharp
using Aurore.Foundation.Core.Entities;

namespace <Root>.Core.Domain.Entities;

public sealed class Order : Entity
{
    public required string Reference { get; init; }

    public decimal Total { get; set; }

    public OrderStatus Status { get; set; } = OrderStatus.Open;
}
```

### 3. Configuration: `src/Infra/Contexts/Configurations/<Entity>Configuration.cs`

Found by `ApplyConfigurationsFromAssembly`, so it needs no registration.

```csharp
using <Root>.Core.Constants;
using <Root>.Core.Domain.Entities;
using Aurore.Foundation.EntityFrameworkCore.Configuration;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;

namespace <Root>.Infra.Contexts.Configurations;

internal sealed class OrderConfiguration : EntityConfigurationBase<Order>
{
    public const string UniqueReferenceIndex = "ux_orders_reference";

    protected override void Extend(EntityTypeBuilder<Order> builder)
    {
        builder.Property(x => x.Reference).HasMaxLength(OrderRules.ReferenceMaxLength);
        builder.Property(x => x.Status).HasConversion<string>().HasMaxLength(OrderRules.StatusMaxLength);

        builder.HasIndex(x => x.Reference).IsUnique().HasDatabaseName(UniqueReferenceIndex);
    }
}
```

- **Text:** every string has `HasMaxLength` from the rules.
- **Enums:** stored as text (`HasConversion<string>()`) with a length.
- **Unique indexes:** named with a `public const` `ux_<table>_<column>`, so the error mapping can point at them.
- **Relationships:** `HasOne(...).WithMany().HasForeignKey(...).OnDelete(DeleteBehavior.Restrict)`, unless the user said otherwise.

### 4. DbSet: `src/Infra/Contexts/AppDbContext.cs`

```csharp
public DbSet<Order> Orders => Set<Order>();
```

The `using <Root>.Core.Domain.Entities;` comes with the first one.

### 5. Conflict error, only for a unique value a client can collide with

1. The error in `AppErrors`, with `/aur:add-error`: `ApplicationError.Conflict("order.reference_taken", "…")`.
2. The map in `AddAppDatabase` (`src/Infra/Configuration/InfraConfiguration.cs`). Add the call if it is not there yet, with `using Aurore.Foundation.EntityFrameworkCore.Features;`, `using <Root>.Core.Errors;` and `using <Root>.Infra.Contexts.Configurations;`:

```csharp
return services
    .AddStandardDbContext<AppDbContext>(postgres)
    .AddUniqueViolationErrors(map => map
        .On(OrderConfiguration.UniqueReferenceIndex, AppErrors.Orders.ReferenceTaken));
```

The unique violation decorator then answers the feature with that error when the insert collides, without a check before the insert, which would race.

## Migration

The skill does not run it; tell the user. While the model is in development there is one migration, recreated each time: `make db-reset` drops the local database, removes every migration, creates `InitialDb` and applies it. After the first release, a change is `make migration-add <Name>`. Read the generated migration for the names and indexes you expect. The tests do not need it: each test class creates its database from the model.

## Verify

1. `dotnet build <solution>` with no warnings, and `dotnet format <solution> --verify-no-changes`.
2. `make test` (`make wsl-test` on Windows): the fixtures create the schema from the model, so a broken configuration fails there.
3. Report the files, the table, the indexes, and that `make db-reset` is the next step.
