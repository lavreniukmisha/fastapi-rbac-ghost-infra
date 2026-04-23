me: adding rbac to a fastapi template. three roles — admin, manager, member. the model currently just has an is_superuser bool. i want a depends factory that takes a list of roles, something like require_roles(UserRole.admin, UserRole.manager). what's the cleanest signature?

claude: standard pattern:

def require_roles(*allowed: UserRole):
    def _check(current_user: CurrentUser) -> User:
        if current_user.role not in allowed:
            raise HTTPException(403, "insufficient privileges")
        return current_user
    return Depends(_check)

RequireAdmin = require_roles(UserRole.admin)
RequireManagerOrAdmin = require_roles(UserRole.admin, UserRole.manager)

then on routes: dependencies=[RequireAdmin]. module-level constants, clear at a glance what each route needs. also greppable.

---

me: ok. for the migration — i want to add the enum column AND backfill from is_superuser in one upgrade(). is that safe in postgres?

claude: yeah, one revision is fine:

userrole = sa.Enum("admin", "manager", "member", name="userrole")

def upgrade():
    userrole.create(op.get_bind(), checkfirst=True)
    op.add_column("user", sa.Column(
        "role", userrole, nullable=False, server_default="member"
    ))
    op.execute("UPDATE \"user\" SET role = 'admin' WHERE is_superuser = true")

server_default covers any rows inserted during the migration window. checkfirst=True on the enum create matters if you'll ever downgrade+upgrade — without it, the second create blows up on "type already exists".

---

me: i also want is_superuser to stay in sync with role going forward, for backward compat with the existing frontend until i regen the codegen.

claude: add another UPDATE to the same migration:

op.execute("UPDATE \"user\" SET is_superuser = (role = 'admin')")

in new code always read role. is_superuser becomes a shadow column — you can drop it in a later migration once nothing reads it anymore.

---

me: in sqlmodel — if i do `role: UserRole = Field(default=UserRole.member)` where UserRole is a str enum, will pydantic serialize it as the plain string value?

claude: yes, as long as you inherit from str:

class UserRole(str, enum.Enum):
    admin = "admin"
    manager = "manager"
    member = "member"

the (str, enum.Enum) pair is what makes it work — both pydantic and sqlmodel handle it right, it'll land in json as "admin" rather than {"value":"admin"} or whatever.

---

me: frontend — tanstack router. i want to redirect to /forbidden if the user is neither admin nor manager. where's the right place to put that?

claude: in the route's beforeLoad:

export const Route = createFileRoute("/_layout/admin")({
  component: Admin,
  beforeLoad: async () => {
    const user = await UsersService.readUserMe()
    if (user.role !== "admin" && user.role !== "manager") {
      throw redirect({ to: "/forbidden" })
    }
  },
})

throw redirect halts the route load. /forbidden is just a regular file route with a component that renders the 403 screen.

---

me: last one. i'm not running the openapi codegen right now (would have to bring the backend up). if i just hand-add role to UserPublic in types.gen.ts, will anything break?

claude: nothing at runtime — it's pure typescript, the json response either contains role or it doesn't, the type is only for your ide. next codegen run overwrites your patch though, so either leave a note at the top or mention it in NOTES.md. for a take-home it's fine.

---

me: ok, going to edit it. thanks.
