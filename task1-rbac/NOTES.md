# Implementation Notes

## Trade-offs

### Role enum vs. separate permissions table

A dedicated `permission` table (with rows like `(role, action, resource)`) would allow fine-grained, runtime-configurable access control. For this scope — three fixed roles with a small, stable permission set — a string enum column is simpler, faster to query, and far easier to reason about. There is no ORM join needed to check access; it is a single field comparison. Adding a permissions table would be the right call once roles need to be customizable per tenant or the permission matrix grows beyond ~10 actions.

### Manual type patch vs. full codegen regen

The project uses `@hey-api/openapi-ts` to generate `frontend/src/client/types.gen.ts` from the live OpenAPI schema. Running the full pipeline requires the backend to be running (Docker stack up), which is out of scope here. Instead, `role` was added directly to `UserPublic`, `UserCreate`, and a new `UserRole` type was declared in `types.gen.ts`. The file header warns it is auto-generated — in a real workflow, commit the `.env` with the codegen target and run `bun run generate-client` (or equivalent) as a CI step after any model change.

### is_superuser backward compatibility

The `is_superuser` column is kept in the database and is set to `true` when `role = admin` (enforced in the migration and in `init_db`). Existing frontend code that checks `is_superuser` before the codegen is refreshed will continue to work. New code reads `role` exclusively. The `User` model exposes an `is_admin` property as an alias. Once the frontend is fully on `role`, `is_superuser` can be deprecated in a follow-up migration.

## What I Would Do With More Time

- **Audit log**: record denied access attempts (user, endpoint, timestamp, role) to a separate table. Useful for security review and debugging unexpected 403s.
- **Row-level security**: add PostgreSQL RLS policies so that even a compromised API key cannot read another tenant's rows at the DB layer.
- **Permissions table**: move to `(role, action, resource)` rows if roles need to be admin-configurable at runtime.
- **Run the codegen pipeline**: `bun run generate-client` to regenerate the full client (services + types) rather than patching types by hand.
- **E2E tests**: Playwright tests covering the admin/metrics route guards and the forbidden page redirect.
- **Token role claim**: embed `role` in the JWT payload so a single decode gives both identity and role without a DB lookup on every request (with appropriate token TTL / revocation strategy).
